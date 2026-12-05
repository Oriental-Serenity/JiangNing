import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import '../theme/app_colors.dart';
import '../services/theme_service.dart';
import '../services/app_settings_service.dart';
import '../models/search_item.dart';
import '../services/app_launcher_service.dart';
import '../services/unified_search_service.dart';
import '../services/search_history_service.dart';
import '../services/clipboard_service.dart';
import '../services/clipboard_history_service.dart';
import '../services/task_service.dart';
import '../services/auth_service.dart';
import '../services/rest_break_session.dart';
import '../services/lnk_resolver.dart';
import '../widgets/search_bar.dart';
import '../widgets/recent_apps_section.dart';
import '../widgets/efficiency_center.dart';
import '../widgets/clipboard_section.dart';
import '../widgets/user_menu_bottom_sheet.dart';
import '../widgets/toast_overlay.dart';
import 'login_page.dart';
import 'settings_page.dart';
import 'mixins/image_actions_mixin.dart';

/// 首页
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  /// 主窗口重新显示后，由 main.dart / 托盘入口调用，把键盘焦点交回搜索框。
  /// 与 onWindowFocus 互补：覆盖窗口已激活但焦点事件尚未送达 Flutter 框架的时序。
  static void requestSearchFocus() => _HomePageState._requestSearchFocus();

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with WindowListener, ImageActionsMixin {
  /// 当前存活的 HomePage 实例（全局唯一），供静态入口转发焦点请求。
  static _HomePageState? _instance;

  static void _requestSearchFocus() {
    final state = _instance;
    if (state != null && state.mounted) {
      state._restoreSearchFocus();
    }
  }

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _isHiding = false;
  int _focusRestoreRequestId = 0;

  List<SearchItem> _searchResults = [];
  int _selectedItemIndex = -1;
  bool _searchExpanded = false;
  int _itemsPerRow = 0;

  bool get _isSearching =>
      _searchController.text.trim().isNotEmpty || pastedImages.isNotEmpty;

  String? get _userAvatarChar {
    final email = AuthService.instance.email;
    if (email == null || email.isEmpty) return null;
    return email[0].toUpperCase();
  }

  @override
  TextEditingController get searchController => _searchController;

  @override
  FocusNode get searchFocusNode => _searchFocusNode;

  @override
  void initState() {
    super.initState();
    _instance = this;
    windowManager.addListener(this);
    _initServices();
    // 监听认证状态变化
    AuthService.instance.authState.listen((_) {
      if (mounted) setState(() {});
    });
    // 首次构建后聚焦输入框
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  Future<void> _initServices() async {
    await UnifiedSearchService.instance.init();
    UnifiedSearchService.instance.onResultsChanged = _onSearchResults;
    UnifiedSearchService.instance.setRecentBoost((item) {
      final rank = AppLauncherService.instance.recentRank(item);
      return rank >= 0 ? (30.0 - rank * 3) : 0;
    });
    _registerAppCommands();
    await AppLauncherService.instance.init();
    await TaskService.instance.init();
    await ClipboardHistoryService.instance.init();

    if (mounted) {
      setState(() {
        _selectedItemIndex = AppLauncherService.instance.recentApps.isNotEmpty
            ? 0
            : -1;
      });
    }
  }

  void _registerAppCommands() {
    UnifiedSearchService.instance.registerAppCommand(
      'app:screenshot',
      () async {
        await handleScreenshot();
      },
    );
    UnifiedSearchService.instance.registerAppCommand(
      'app:clear-clipboard',
      () async {
        await ClipboardService.instance.clear();
      },
    );
    UnifiedSearchService.instance.registerAppCommand('app:exit', () async {
      exit(0);
    });
  }

  @override
  void dispose() {
    _focusRestoreRequestId++;
    if (_instance == this) _instance = null;
    windowManager.removeListener(this);
    UnifiedSearchService.instance.onResultsChanged = null;
    UnifiedSearchService.instance.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    disposeImages();
    super.dispose();
  }

  @override
  void onWindowBlur() {
    if (_isHiding ||
        isCapturingScreenshot ||
        isPickingDirectory ||
        RestBreakSession.instance.isActive) {
      return;
    }
    _isHiding = true;
    windowManager.hide().then((_) => _isHiding = false);
  }

  @override
  void onWindowFocus() {
    if (RestBreakSession.instance.isActive) return;
    // 窗口显示/获得焦点时，自动聚焦输入框
    _restoreSearchFocus();
    // 无搜索内容时，默认选中第一个最近使用
    if (_searchController.text.trim().isEmpty && pastedImages.isEmpty) {
      final recents = AppLauncherService.instance.recentApps;
      if (mounted && recents.isNotEmpty && _selectedItemIndex != 0) {
        setState(() => _selectedItemIndex = 0);
      }
    }
  }

  void _restoreSearchFocus() {
    if (!mounted) return;
    final requestId = ++_focusRestoreRequestId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _retrySearchFocus(requestId);
    });
  }

  Future<void> _retrySearchFocus(int requestId) async {
    const retryDelays = <Duration>[
      Duration.zero,
      Duration(milliseconds: 40),
      Duration(milliseconds: 100),
      Duration(milliseconds: 180),
    ];
    for (final delay in retryDelays) {
      if (delay != Duration.zero) await Future<void>.delayed(delay);
      if (!mounted || requestId != _focusRestoreRequestId) return;
      _searchFocusNode.requestFocus();
      await Future<void>.delayed(Duration.zero);
      if (_searchFocusNode.hasFocus) return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        ThemeService.instance,
        AppSettingsService.instance,
      ]),
      builder: (context, _) {
        return Scaffold(
          body: Container(
            color: AppColors.pageBg,
            child: Column(
              children: [
                AppSearchBar(
                  hintText: AppSettingsService.instance.searchHintText,
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  onSelectUp: _moveUp,
                  onSelectDown: _moveDown,
                  onSelectLeft: _moveLeft,
                  onSelectRight: _moveRight,
                  onActivateSelection: _activateSelection,
                  hasSelectableItems:
                      pastedImages.isNotEmpty || _visibleItems.isNotEmpty,
                  imageBytesList: pastedImageBytes,
                  selectedImageIndex: selectedImageIndex,
                  onImageSelected: (index) {
                    setState(() => selectedImageIndex = index);
                  },
                  onRemoveImage: removeImage,
                  onImagePasted: handleImagePasted,
                  onScreenshot: handleScreenshot,
                  onEscape: _hideWindow,
                  onSettings: _openSettings,
                  onLogin: _handleUserButton,
                  onPluginMarket: _handlePluginMarket,
                  userAvatarChar: _userAvatarChar,
                ),
                Expanded(
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context)
                        .copyWith(scrollbars: false),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 8),
                          if (pastedImages.isNotEmpty)
                            buildImageSection()
                          else
                            LayoutBuilder(
                              builder: (context, constraints) {
                                _itemsPerRow = (constraints.maxWidth / 92)
                                    .floor();
                                return RecentAppsSection(
                                  apps: _isSearching
                                      ? _searchResults
                                      : AppLauncherService.instance.recentApps,
                                  title: _isSearching ? '搜索结果' : '最近使用',
                                  isSearchMode: _isSearching,
                                  keyword: _searchController.text,
                                  selectedIndex: _selectedItemIndex,
                                  onAppTap: _handleItemActivate,
                                  onExpand: _handleExpand,
                                  expanded: _searchExpanded,
                                  onExpandedChanged: (v) =>
                                      setState(() => _searchExpanded = v),
                                  itemsPerRow: _itemsPerRow,
                                  onRemoveRecent: (app) async {
                                    await AppLauncherService.instance
                                        .removeRecent(app);
                                    if (mounted) setState(() {});
                                  },
                                  onClearRecent: () async {
                                    await AppLauncherService.instance
                                        .clearRecent();
                                    if (mounted) setState(() {});
                                  },
                                  onOpenFileLocation: _openFileLocation,
                                  onCopyFilePath: _copyFilePath,
                                );
                              },
                            ),
                          const SizedBox(height: 24),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: SizedBox(
                              height: 350,
                              child: Row(
                                children: [
                                  Expanded(child: const ClipboardSection()),
                                  const SizedBox(width: 16),
                                  Expanded(child: const EfficiencyCenter()),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==================== 搜索结果回调 ====================

  void _onSearchResults(List<SearchItem> results) {
    if (!mounted) return;
    final previousItems = _visibleItems;
    final previousId =
        _selectedItemIndex >= 0 && _selectedItemIndex < previousItems.length
        ? previousItems[_selectedItemIndex].id
        : null;
    setState(() {
      _searchResults = results;
      _searchExpanded = false;
      if (_searchController.text.trim().isEmpty) {
        // 搜索框清空，回到最近使用，选中第一个
        _selectedItemIndex = AppLauncherService.instance.recentApps.isNotEmpty
            ? 0
            : -1;
      } else {
        if (results.isEmpty) {
          _selectedItemIndex = -1;
        } else {
          final preservedIndex = previousId == null
              ? -1
              : results.indexWhere((item) => item.id == previousId);
          _selectedItemIndex = preservedIndex >= 0 ? preservedIndex : 0;
        }
      }
    });
  }

  List<SearchItem> get _visibleItems =>
      _isSearching ? _searchResults : AppLauncherService.instance.recentApps;

  // ==================== 键盘导航 ====================

  void _moveLeft() {
    if (pastedImages.isNotEmpty) return;
    final items = _visibleItems;
    if (items.isEmpty) return;
    setState(() {
      if (_selectedItemIndex < 0) {
        _selectedItemIndex = 0;
      } else if (_selectedItemIndex <= 0) {
        _selectedItemIndex = items.length - 1;
      } else {
        _selectedItemIndex--;
      }
    });
  }

  void _moveRight() {
    if (pastedImages.isNotEmpty) return;
    final items = _visibleItems;
    if (items.isEmpty) return;
    setState(() {
      if (_selectedItemIndex < 0) {
        _selectedItemIndex = 0;
      } else if (_selectedItemIndex >= items.length - 1) {
        _selectedItemIndex = 0;
      } else {
        _selectedItemIndex++;
      }
    });
  }

  void _moveUp() {
    if (pastedImages.isNotEmpty) return;
    final items = _visibleItems;
    if (items.isEmpty) return;
    if (_selectedItemIndex < 0) {
      setState(() => _selectedItemIndex = 0);
      return;
    }

    // 未展开时，上键 = 左移
    if (!_searchExpanded || _itemsPerRow <= 0) {
      _moveLeft();
      return;
    }

    // 展开后，上移一行
    setState(() {
      final newIndex = _selectedItemIndex - _itemsPerRow;
      if (newIndex < 0) {
        // 到第一行，跳到最后一行对应列
        final col = _selectedItemIndex % _itemsPerRow;
        final lastRowStart =
            ((items.length - 1) ~/ _itemsPerRow) * _itemsPerRow;
        var target = lastRowStart + col;
        if (target >= items.length) target = items.length - 1;
        _selectedItemIndex = target;
      } else {
        _selectedItemIndex = newIndex;
      }
    });
  }

  void _moveDown() {
    if (pastedImages.isNotEmpty) return;
    final items = _visibleItems;
    if (items.isEmpty) return;
    if (_selectedItemIndex < 0) {
      setState(() => _selectedItemIndex = 0);
      return;
    }

    // 未展开且有更多结果时，按下键自动展开
    if (!_searchExpanded && _itemsPerRow > 0 && items.length > _itemsPerRow) {
      setState(() {
        _searchExpanded = true;
        final column = _selectedItemIndex % _itemsPerRow;
        final secondRowStart = _itemsPerRow;
        final secondRowEnd = items.length < _itemsPerRow * 2
            ? items.length - 1
            : _itemsPerRow * 2 - 1;
        final target = secondRowStart + column;
        _selectedItemIndex = target > secondRowEnd ? secondRowEnd : target;
      });
      return;
    }

    // 未展开但没有更多，下键 = 右移
    if (!_searchExpanded || _itemsPerRow <= 0) {
      _moveRight();
      return;
    }

    // 展开后，下移一行
    setState(() {
      final currentRow = _selectedItemIndex ~/ _itemsPerRow;
      final column = _selectedItemIndex % _itemsPerRow;
      final rowCount = (items.length + _itemsPerRow - 1) ~/ _itemsPerRow;
      final nextRow = currentRow + 1;
      if (nextRow >= rowCount) {
        // 到最后一行，跳到第一行对应列
        _selectedItemIndex = column < items.length ? column : 0;
      } else {
        final rowStart = nextRow * _itemsPerRow;
        final rowEnd = items.length < rowStart + _itemsPerRow
            ? items.length - 1
            : rowStart + _itemsPerRow - 1;
        final target = rowStart + column;
        _selectedItemIndex = target > rowEnd ? rowEnd : target;
      }
    });
  }

  void _activateSelection() {
    if (pastedImages.isNotEmpty) {
      openSelectedImage();
      return;
    }
    final items = _visibleItems;
    if (_selectedItemIndex < 0 || _selectedItemIndex >= items.length) return;
    _handleItemActivate(items[_selectedItemIndex]);
  }

  // ==================== 条目激活 ====================

  Future<void> _handleItemActivate(SearchItem item) async {
    final keyword = _searchController.text.trim();
    if (keyword.isNotEmpty) {
      await SearchHistoryService.instance.add(keyword);
    }

    if (item.category == SearchCategory.app) {
      await AppLauncherService.instance.launch(item);
    } else {
      await UnifiedSearchService.instance.activate(item, keyword: keyword);
      if (item.category == SearchCategory.folder) {
        await AppLauncherService.instance.addToRecent(item);
      }
    }
    _clearSearchAndReset(focusInput: false);
    // 创建待办在当前主窗口内完成，保留窗口方便继续录入；其他结果沿用隐藏行为。
    if (item.category != SearchCategory.task) {
      _hideWindow();
    }
  }

  void _hideWindow() {
    _searchFocusNode.unfocus();
    windowManager.hide();
  }

  void _clearSearchAndReset({bool focusInput = true}) {
    _searchController.clear();
    UnifiedSearchService.instance.clear();
    setState(() {
      _searchResults = [];
      _selectedItemIndex = AppLauncherService.instance.recentApps.isNotEmpty
          ? 0
          : -1;
    });
    if (focusInput) focusSearchInput();
  }

  // ==================== 右键菜单操作 ====================

  /// 打开文件所在位置（.lnk 先解析目标路径）
  void _openFileLocation(SearchItem item) {
    final path = item.lnkPath ?? item.target ?? '';
    if (path.isEmpty) return;
    // .lnk 快捷方式：解析目标 exe 路径
    var target = path;
    if (path.toLowerCase().endsWith('.lnk')) {
      final resolved = LnkResolver.instance.resolve(path);
      if (resolved != null && resolved.isNotEmpty) {
        target = resolved;
      }
    }
    try {
      Process.start('cmd', [
        '/c',
        'explorer',
        '/select,',
        target,
      ], runInShell: true);
    } catch (_) {}
  }

  /// 复制文件路径到剪贴板（.lnk 复制解析后的目标路径），并显示反馈
  void _copyFilePath(SearchItem item) {
    final path = item.lnkPath ?? item.target ?? '';
    if (path.isEmpty) return;
    var target = path;
    if (path.toLowerCase().endsWith('.lnk')) {
      final resolved = LnkResolver.instance.resolve(path);
      if (resolved != null && resolved.isNotEmpty) {
        target = resolved;
      }
    }
    Clipboard.setData(ClipboardData(text: target));
    ToastOverlay.show(context, '已复制：$target');
  }

  // ==================== 占位回调 ====================

  void _handleExpand() => debugPrint('展开全部');

  void _handlePluginMarket() => debugPrint('插件市场');

  void _openSettings() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SettingsPage()));
  }

  /// 右上角用户按钮：未登录弹登录框，已登录显示用户菜单
  void _handleUserButton() {
    if (!AuthService.instance.isLoggedIn) {
      _showAuthDialog();
      return;
    }
    _showUserMenu();
  }

  Future<void> _showAuthDialog() async {
    final result = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const LoginPage()));
    if (result == true && mounted) {
      setState(() {});
    }
  }

  void _showUserMenu() {
    UserMenuBottomSheet.show(context, onOpenSettings: _openSettings);
  }
}
