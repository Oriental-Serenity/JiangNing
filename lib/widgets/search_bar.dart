import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../theme/app_colors.dart';
import '../services/theme_service.dart';
import '../services/app_settings_service.dart';
import '../services/unified_search_service.dart';
import '../services/clipboard_service.dart';
import '../navigator_key.dart';
import 'search_bar_components.dart';

/// 顶部搜索栏
class AppSearchBar extends StatefulWidget {
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final String hintText;
  final VoidCallback? onLogin;
  final VoidCallback? onPluginMarket;
  final VoidCallback? onSettings;
  final String? userAvatarChar; // 已登录时显示用户首字母
  final VoidCallback? onSelectUp;
  final VoidCallback? onSelectDown;
  final VoidCallback? onSelectLeft;
  final VoidCallback? onSelectRight;
  final VoidCallback? onActivateSelection;
  final VoidCallback? onEscape;
  final bool hasSelectableItems;

  final List<Uint8List> imageBytesList;
  final ValueChanged<int>? onRemoveImage;
  final ValueChanged<ui.Image>? onImagePasted;
  final VoidCallback? onScreenshot;
  final int selectedImageIndex;
  final ValueChanged<int>? onImageSelected;

  const AppSearchBar({
    super.key,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.hintText = '输入或者粘贴文本/图片试试吧',
    this.onLogin,
    this.onPluginMarket,
    this.onSettings,
    this.userAvatarChar,
    this.onSelectUp,
    this.onSelectDown,
    this.onSelectLeft,
    this.onSelectRight,
    this.onActivateSelection,
    this.onEscape,
    this.hasSelectableItems = false,
    this.imageBytesList = const [],
    this.onRemoveImage,
    this.onImagePasted,
    this.onScreenshot,
    this.selectedImageIndex = -1,
    this.onImageSelected,
  });

  @override
  State<AppSearchBar> createState() => _AppSearchBarState();
}

class _AppSearchBarState extends State<AppSearchBar> {
  bool get _hasImages => widget.imageBytesList.isNotEmpty;

  bool _activateCurrentSelection() {
    if (!widget.hasSelectableItems) return false;
    final callback = widget.onActivateSelection;
    if (callback == null) return false;
    callback();
    return true;
  }

  bool get _isComposing {
    final value = widget.controller?.value;
    return value != null &&
        value.composing.isValid &&
        !value.composing.isCollapsed;
  }

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_onTextChanged);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    widget.controller?.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    if (_hasImages) return;
    final text = widget.controller?.text ?? '';
    UnifiedSearchService.instance.query(text);
    widget.onChanged?.call(text);
  }

  Future<void> _readClipboardImage() async {
    final image = await ClipboardService.instance.getImage();
    if (image != null) {
      widget.onImagePasted?.call(image);
    }
  }

  bool _handleHardwareKey(KeyEvent event) {
    final isEnter =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    if (isEnter) {
      if (event is! KeyDownEvent) return false;

      // Enter is handled here so the text field cannot submit or insert a newline.
      if (widget.focusNode?.hasFocus != true) return false;
      // 与 ZTools 一致：输入法正在组合/候选确认时，Enter 交给输入法。
      if (_isComposing) return false;
      return _activateCurrentSelection();
    }
    if (event is! KeyDownEvent) return false;

    // Esc：有图片清图片，有文本清文本，都没有则隐藏窗口
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (_hasImages) {
        final index = widget.selectedImageIndex >= 0
            ? widget.selectedImageIndex
            : widget.imageBytesList.length - 1;
        widget.onRemoveImage?.call(index);
        return true;
      }
      final text = widget.controller?.text ?? '';
      if (text.isNotEmpty) {
        widget.controller?.clear();
        return true;
      }
      // 有其他全屏路由在前台时（效率中心、设置页等），不隐藏窗口，让前台路由处理 ESC
      final navContext = appNavigatorKey.currentContext;
      if (navContext != null && Navigator.of(navContext).canPop()) {
        return false;
      }
      widget.onEscape?.call();
      return true;
    }

    if (_hasImages && event.logicalKey == LogicalKeyboardKey.backspace) {
      final index = widget.selectedImageIndex >= 0
          ? widget.selectedImageIndex
          : widget.imageBytesList.length - 1;
      widget.onRemoveImage?.call(index);
      return true;
    }

    if (event.logicalKey == LogicalKeyboardKey.keyV &&
        HardwareKeyboard.instance.isControlPressed) {
      if (!ClipboardService.instance.hasImage()) return false;
      _readClipboardImage();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeService.instance,
      builder: (context, _) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const WindowDragBar(height: 8),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Container(
                      height: _hasImages ? 98 : 52,
                      decoration: BoxDecoration(
                        color: AppColors.cardBg,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: _hasImages ? 8 : 0,
                        ),
                        child: _hasImages
                            ? _buildImagePastePanel()
                            : _buildTextInput(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TopActionButton(
                    icon: Icons.person,
                    tooltip: widget.userAvatarChar != null ? '用户中心' : '用户登录',
                    bgColor: AppTheme.accentBlue,
                    iconColor: Colors.white,
                    label: widget.userAvatarChar,
                    onTap: widget.onLogin,
                  ),
                  // const SizedBox(width: 8),
                  // TopActionButton(
                  //   icon: Icons.apps,
                  //   tooltip: '插件市场',
                  //   bgColor: AppTheme.accentPurple,
                  //   iconColor: Colors.white,
                  //   onTap: widget.onPluginMarket,
                  // ),
                  const SizedBox(width: 8),
                  TopActionButton(
                    icon: Icons.settings,
                    tooltip: '设置',
                    bgColor: AppTheme.accentOrange,
                    iconColor: Colors.white,
                    onTap: widget.onSettings,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTextInput() {
    return Row(
      children: [
        Icon(Icons.search, color: AppColors.textSecondary, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Focus(
            canRequestFocus: false,
            onKeyEvent: (_, event) {
              if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
                return KeyEventResult.ignored;
              }
              final key = event.logicalKey;
              if (key == LogicalKeyboardKey.arrowUp) {
                widget.onSelectUp?.call();
              } else if (key == LogicalKeyboardKey.arrowDown) {
                widget.onSelectDown?.call();
              } else if (key == LogicalKeyboardKey.arrowLeft) {
                widget.onSelectLeft?.call();
              } else if (key == LogicalKeyboardKey.arrowRight) {
                widget.onSelectRight?.call();
              } else {
                return KeyEventResult.ignored;
              }
              return KeyEventResult.handled;
            },
            child: TextField(
              controller: widget.controller,
              focusNode: widget.focusNode,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.done,
              maxLines: 1,
              onChanged: widget.onChanged,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: widget.hintText,
                hintStyle: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textHint,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ),
        _buildShortcutHint(),
        const SizedBox(width: 6),
        _buildScreenshotButton(),
      ],
    );
  }

  Widget _buildImagePastePanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.image_outlined,
              color: AppTheme.accentBlue,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '已粘贴 ${widget.imageBytesList.length} 张图片',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            _buildScreenshotButton(),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: widget.imageBytesList.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) => _buildThumbnail(index),
          ),
        ),
      ],
    );
  }

  Widget _buildThumbnail(int index) {
    final isSelected = index == widget.selectedImageIndex;
    return GestureDetector(
      onTap: () => widget.onImageSelected?.call(index),
      child: AnimatedScale(
        scale: isSelected ? 1.05 : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              width: 74,
              height: 54,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF4F86F7)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                boxShadow: isSelected
                    ? const [
                        BoxShadow(
                          color: Color(0x554F86F7),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Image.memory(
                  widget.imageBytesList[index],
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
            ),
            Positioned(
              right: -5,
              top: -5,
              child: GestureDetector(
                onTap: () => widget.onRemoveImage?.call(index),
                child: Container(
                  width: 17,
                  height: 17,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFEF476F)
                        : const Color(0xFF6F88A8),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.close, size: 11, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShortcutHint() {
    return ListenableBuilder(
      listenable: AppSettingsService.instance,
      builder: (context, _) {
        final display = HotKeyHelper.formatCompact(
          AppSettingsService.instance.toggleHotKey,
        );
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.inputBg,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            display,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        );
      },
    );
  }

  Widget _buildScreenshotButton() {
    return GestureDetector(
      onTap: widget.onScreenshot,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppTheme.iconBgGray,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(Icons.camera_alt, size: 16, color: AppTheme.textSecondary),
      ),
    );
  }
}

/// 方向键 Intent
