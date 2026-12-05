import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hotkey_manager/hotkey_manager.dart';

import 'startup_service.dart';
import 'clipboard_history_service.dart';

/// 剪贴板点击行为
enum ClipboardClickBehavior {
  paste, // 输入填充（后台粘贴到之前聚焦的输入框）
  copy, // 只复制
  pasteAndCopy, // 输入并复制
}

/// 笔记点击行为
enum NoteClickBehavior {
  copy, // 只复制到剪贴板
  pasteAndCopy, // 输入并复制（复制 + 上屏到前台输入框）
}

/// 快捷键辅助：存储格式 "ctrl+space"，显示格式 "Ctrl + Space"
class HotKeyHelper {
  static String format(String stored) {
    final parts = stored.split('+');
    return parts
        .map((p) {
          switch (p) {
            case 'ctrl':
              return 'Ctrl';
            case 'shift':
              return 'Shift';
            case 'alt':
              return 'Alt';
            case 'meta':
              return 'Win';
            case 'space':
              return 'Space';
            case 'escape':
              return 'Esc';
            case 'enter':
              return 'Enter';
            case 'tab':
              return 'Tab';
            case 'backspace':
              return 'Backspace';
            case 'delete':
              return 'Delete';
            case 'insert':
              return 'Insert';
            case 'home':
              return 'Home';
            case 'end':
              return 'End';
            case 'pageup':
              return 'PageUp';
            case 'pagedown':
              return 'PageDown';
            case 'arrowup':
              return '↑';
            case 'arrowdown':
              return '↓';
            case 'arrowleft':
              return '←';
            case 'arrowright':
              return '→';
            default:
              if (p.startsWith('f') && p.length <= 3) return p.toUpperCase();
              return p.toUpperCase();
          }
        })
        .join(' + ');
  }

  /// 紧凑显示（无空格），用于搜索栏提示
  static String formatCompact(String stored) =>
      format(stored).replaceAll(' ', '');

  static HotKey? parse(String stored) {
    final parts = stored.split('+');
    if (parts.isEmpty) return null;
    final keyStr = parts.last;
    final modifiers = <KeyModifier>[];
    for (final p in parts.sublist(0, parts.length - 1)) {
      switch (p) {
        case 'ctrl':
          modifiers.add(KeyModifier.control);
          break;
        case 'shift':
          modifiers.add(KeyModifier.shift);
          break;
        case 'alt':
          modifiers.add(KeyModifier.alt);
          break;
        case 'meta':
          modifiers.add(KeyModifier.meta);
          break;
      }
    }
    final keyCode = _mapKeyCode(keyStr);
    if (keyCode == null) return null;
    return HotKey(keyCode, modifiers: modifiers, scope: HotKeyScope.system);
  }

  /// 从 LogicalKeyboardKey 映射到存储字符串的键名部分
  static String? fromLogicalKey(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.space) return 'space';
    if (key == LogicalKeyboardKey.escape) return 'escape';
    if (key == LogicalKeyboardKey.enter) return 'enter';
    if (key == LogicalKeyboardKey.tab) return 'tab';
    if (key == LogicalKeyboardKey.backspace) return 'backspace';
    if (key == LogicalKeyboardKey.delete) return 'delete';
    if (key == LogicalKeyboardKey.insert) return 'insert';
    if (key == LogicalKeyboardKey.home) return 'home';
    if (key == LogicalKeyboardKey.end) return 'end';
    if (key == LogicalKeyboardKey.pageUp) return 'pageup';
    if (key == LogicalKeyboardKey.pageDown) return 'pagedown';
    if (key == LogicalKeyboardKey.arrowUp) return 'arrowup';
    if (key == LogicalKeyboardKey.arrowDown) return 'arrowdown';
    if (key == LogicalKeyboardKey.arrowLeft) return 'arrowleft';
    if (key == LogicalKeyboardKey.arrowRight) return 'arrowright';
    // F1-F12
    final fKeys = <LogicalKeyboardKey>[
      LogicalKeyboardKey.f1,
      LogicalKeyboardKey.f2,
      LogicalKeyboardKey.f3,
      LogicalKeyboardKey.f4,
      LogicalKeyboardKey.f5,
      LogicalKeyboardKey.f6,
      LogicalKeyboardKey.f7,
      LogicalKeyboardKey.f8,
      LogicalKeyboardKey.f9,
      LogicalKeyboardKey.f10,
      LogicalKeyboardKey.f11,
      LogicalKeyboardKey.f12,
    ];
    final fIndex = fKeys.indexOf(key);
    if (fIndex >= 0) return 'f${fIndex + 1}';
    // 数字 0-9
    final digits = {
      LogicalKeyboardKey.digit0: '0',
      LogicalKeyboardKey.digit1: '1',
      LogicalKeyboardKey.digit2: '2',
      LogicalKeyboardKey.digit3: '3',
      LogicalKeyboardKey.digit4: '4',
      LogicalKeyboardKey.digit5: '5',
      LogicalKeyboardKey.digit6: '6',
      LogicalKeyboardKey.digit7: '7',
      LogicalKeyboardKey.digit8: '8',
      LogicalKeyboardKey.digit9: '9',
    };
    if (digits.containsKey(key)) return digits[key];
    // 字母 a-z
    final label = key.keyLabel;
    if (label.length == 1 && RegExp(r'[a-zA-Z]').hasMatch(label)) {
      return label.toLowerCase();
    }
    return null;
  }

  static KeyCode? _mapKeyCode(String keyStr) {
    switch (keyStr) {
      case 'space':
        return KeyCode.space;
      case 'escape':
        return KeyCode.escape;
      case 'enter':
        return KeyCode.enter;
      case 'tab':
        return KeyCode.tab;
      case 'backspace':
        return KeyCode.backspace;
      case 'delete':
        return KeyCode.delete;
      case 'insert':
        return KeyCode.insert;
      case 'home':
        return KeyCode.home;
      case 'end':
        return KeyCode.end;
      case 'pageup':
        return KeyCode.pageUp;
      case 'pagedown':
        return KeyCode.pageDown;
      case 'arrowup':
        return KeyCode.arrowUp;
      case 'arrowdown':
        return KeyCode.arrowDown;
      case 'arrowleft':
        return KeyCode.arrowLeft;
      case 'arrowright':
        return KeyCode.arrowRight;
      case '0':
        return KeyCode.digit0;
      case '1':
        return KeyCode.digit1;
      case '2':
        return KeyCode.digit2;
      case '3':
        return KeyCode.digit3;
      case '4':
        return KeyCode.digit4;
      case '5':
        return KeyCode.digit5;
      case '6':
        return KeyCode.digit6;
      case '7':
        return KeyCode.digit7;
      case '8':
        return KeyCode.digit8;
      case '9':
        return KeyCode.digit9;
      default:
        // F1-F12
        if (keyStr.startsWith('f') && keyStr.length <= 3) {
          final n = int.tryParse(keyStr.substring(1));
          if (n != null && n >= 1 && n <= 12) {
            return KeyCode.values.firstWhere(
              (k) => k.name == 'f$n',
              orElse: () => KeyCode.f1,
            );
          }
        }
        // 字母 a-z
        if (keyStr.length == 1 && RegExp(r'[a-z]').hasMatch(keyStr)) {
          return KeyCode.values.firstWhere(
            (k) => k.name == 'key${keyStr.toUpperCase()}',
            orElse: () => KeyCode.keyA,
          );
        }
        return null;
    }
  }
}

/// 休息界面插画定义
class RestBackground {
  final String name;
  final String asset;
  final bool isRandom;

  const RestBackground({
    required this.name,
    required this.asset,
    this.isRandom = false,
  });
}

/// 应用设置服务 - 管理通用设置与持久化
class AppSettingsService extends ChangeNotifier {
  AppSettingsService._();
  static final AppSettingsService instance = AppSettingsService._();

  /// 休息界面插画列表（运行时从 assets/cat/ 智能扫描，第一个是随机）
  List<RestBackground> restBackgrounds = [];

  static const String _clipboardBehaviorKey = 'clipboard_click_behavior';
  static const String _clipboardMaxCountKey = 'clipboard_max_count';
  static const String _folderSearchDepthKey = 'folder_search_depth';
  static const String _noteBehaviorKey = 'note_click_behavior';
  static const String _toggleHotKeyKey = 'toggle_hotkey';
  static const String _restBackgroundKey = 'rest_background';
  static const String _specifiedBgKey = 'specified_background';
  static const String _randomBgExcludeKey = 'random_bg_exclude';
  static const String _legacyRandomBgExcludeKey = 'random_bg_pool';
  static const String _showTrayKey = 'show_tray';
  static const String _searchHintTextKey = 'search_hint_text';
  static const String _cloudSyncIntervalKey = 'cloud_sync_interval_minutes';
  static const String _autoStartKey = 'auto_start';
  static const String defaultSearchHintText = '输入或者粘贴文本/图片试试吧';

  /// 剪贴板记录条数范围
  static const int defaultClipboardMaxCount = 200;
  static const int minClipboardMaxCount = 50;
  static const int maxClipboardMaxCount = 1000;
  static const int clipboardMaxCountStep = 50;
  static const int defaultFolderSearchDepth = 1;
  static const int minFolderSearchDepth = 0;
  static const int maxFolderSearchDepth = 5;
  static const int defaultCloudSyncIntervalMinutes = 30;
  static const int minCloudSyncIntervalMinutes = 5;
  static const int maxCloudSyncIntervalMinutes = 30;
  static const int cloudSyncIntervalStep = 5;

  ClipboardClickBehavior _clipboardBehavior =
      ClipboardClickBehavior.pasteAndCopy;
  ClipboardClickBehavior get clipboardBehavior => _clipboardBehavior;

  NoteClickBehavior _noteBehavior = NoteClickBehavior.pasteAndCopy;
  NoteClickBehavior get noteBehavior => _noteBehavior;

  int _clipboardMaxCount = defaultClipboardMaxCount;
  int get clipboardMaxCount => _clipboardMaxCount;

  int _folderSearchDepth = defaultFolderSearchDepth;
  int get folderSearchDepth => _folderSearchDepth;

  String _toggleHotKey = 'ctrl+space';
  String get toggleHotKey => _toggleHotKey;

  String _restBackground = 'random';
  String get restBackground => _restBackground;
  String _specifiedBackground = '';
  String get specifiedBackground => _specifiedBackground;

  Set<String> _randomBgExclude = {};
  Set<String> get randomBgExclude => _randomBgExclude;

  bool _showTray = true;
  bool get showTray => _showTray;

  String _searchHintText = defaultSearchHintText;
  String get searchHintText => _searchHintText;

  int _cloudSyncIntervalMinutes = defaultCloudSyncIntervalMinutes;
  int get cloudSyncIntervalMinutes => _cloudSyncIntervalMinutes;

  /// 开机自启
  bool _autoStart = true;
  bool get autoStart => _autoStart;

  HotKey? _registeredHotKey;
  bool _isSuspended = false;

  /// 窗口切换回调，由 main.dart 注入
  Future<void> Function()? toggleWindowCallback;

  static const String defaultToggleHotKey = 'ctrl+space';

  Future<void> init() async {
    await _loadRestBackgrounds();
    _clipboardBehavior = ClipboardClickBehavior.pasteAndCopy;
    _noteBehavior = NoteClickBehavior.pasteAndCopy;
    _clipboardMaxCount = defaultClipboardMaxCount;
    _folderSearchDepth = defaultFolderSearchDepth;
    _toggleHotKey = defaultToggleHotKey;
    _restBackground = 'random';
    _specifiedBackground = '';
    _randomBgExclude = {};
    _showTray = true;
    _searchHintText = defaultSearchHintText;
    _cloudSyncIntervalMinutes = defaultCloudSyncIntervalMinutes;
    final prefs = await SharedPreferences.getInstance();
    final savedBehavior = prefs.getString(_clipboardBehaviorKey);
    if (savedBehavior != null) {
      _clipboardBehavior = ClipboardClickBehavior.values.firstWhere(
        (e) => e.name == savedBehavior,
        orElse: () => ClipboardClickBehavior.pasteAndCopy,
      );
    }
    final savedNoteBehavior = prefs.getString(_noteBehaviorKey);
    if (savedNoteBehavior != null) {
      _noteBehavior = NoteClickBehavior.values.firstWhere(
        (e) => e.name == savedNoteBehavior,
        orElse: () => NoteClickBehavior.pasteAndCopy,
      );
    }
    final savedMaxCount = prefs.getInt(_clipboardMaxCountKey);
    if (savedMaxCount != null &&
        savedMaxCount >= minClipboardMaxCount &&
        savedMaxCount <= maxClipboardMaxCount) {
      _clipboardMaxCount = savedMaxCount;
    }
    final savedFolderSearchDepth = prefs.getInt(_folderSearchDepthKey);
    if (savedFolderSearchDepth != null) {
      _folderSearchDepth = savedFolderSearchDepth.clamp(
        minFolderSearchDepth,
        maxFolderSearchDepth,
      );
    }
    final savedHotKey = prefs.getString(_toggleHotKeyKey);
    if (savedHotKey != null && savedHotKey.isNotEmpty) {
      _toggleHotKey = savedHotKey;
    }
    final savedBg = prefs.getString(_restBackgroundKey);
    if (savedBg != null && savedBg.isNotEmpty) {
      _restBackground = savedBg;
    }
    _specifiedBackground = prefs.getString(_specifiedBgKey) ?? '';
    await _loadRandomBgExclude(prefs);
    _showTray = prefs.getBool(_showTrayKey) ?? true;
    final savedSearchHint = prefs.getString(_searchHintTextKey)?.trim();
    if (savedSearchHint != null && savedSearchHint.isNotEmpty) {
      _searchHintText = savedSearchHint;
    }
    final savedSyncInterval = prefs.getInt(_cloudSyncIntervalKey);
    if (savedSyncInterval != null) {
      _cloudSyncIntervalMinutes = _normalizeSyncInterval(savedSyncInterval);
    }
    // 开机自启固定开启。无论历史配置为何值，都用当前 exe 路径刷新注册表。
    final ok = await StartupService.instance.setEnabled(true);
    _autoStart = ok;
    await prefs.setBool(_autoStartKey, ok);
    notifyListeners();
    // 完整恢复可能改写了剪贴板上限，设置装载后按新上限裁剪历史
    // （启动阶段剪贴板服务尚未装载时为空列表，调用为空操作）
    ClipboardHistoryService.instance.applyMaxCount();
  }

  Future<void> setClipboardBehavior(ClipboardClickBehavior behavior) async {
    _clipboardBehavior = behavior;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clipboardBehaviorKey, behavior.name);
  }

  Future<void> setNoteBehavior(NoteClickBehavior behavior) async {
    _noteBehavior = behavior;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_noteBehaviorKey, behavior.name);
  }

  /// 设置剪贴板记录最大条数，并立即裁剪已有历史
  Future<void> setClipboardMaxCount(int value) async {
    final clamped = value.clamp(minClipboardMaxCount, maxClipboardMaxCount);
    if (_clipboardMaxCount == clamped) return;
    _clipboardMaxCount = clamped;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_clipboardMaxCountKey, clamped);
    ClipboardHistoryService.instance.applyMaxCount();
  }

  Future<void> setFolderSearchDepth(int value) async {
    final normalized = value.clamp(minFolderSearchDepth, maxFolderSearchDepth);
    if (_folderSearchDepth == normalized) return;
    _folderSearchDepth = normalized;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_folderSearchDepthKey, normalized);
  }

  /// 设置新的切换快捷键，并重新注册全局热键
  Future<void> setToggleHotKey(String value) async {
    if (value == _toggleHotKey || value.isEmpty) return;
    _toggleHotKey = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_toggleHotKeyKey, value);
    if (!_isSuspended) {
      await _reRegisterHotKey();
    }
  }

  /// 恢复默认快捷键
  Future<void> resetToggleHotKey() async {
    if (_toggleHotKey == defaultToggleHotKey) return;
    _toggleHotKey = defaultToggleHotKey;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_toggleHotKeyKey, defaultToggleHotKey);
    if (!_isSuspended) {
      await _reRegisterHotKey();
    }
  }

  /// 智能扫描 assets/cat/ 目录下的所有图片文件
  Future<void> _loadRestBackgrounds() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final catAssets =
          manifest
              .listAssets()
              .where((path) => path.startsWith('assets/cat/'))
              .where((path) {
                final ext = path.split('.').last.toLowerCase();
                return ext == 'png' ||
                    ext == 'jpg' ||
                    ext == 'jpeg' ||
                    ext == 'gif' ||
                    ext == 'webp';
              })
              .toList()
            ..sort();

      restBackgrounds = [
        const RestBackground(name: '随机', asset: 'random', isRandom: true),
        ...catAssets.map((path) {
          final fileName = path.split('/').last;
          final dotIndex = fileName.lastIndexOf('.');
          final name = dotIndex > 0
              ? fileName.substring(0, dotIndex)
              : fileName;
          return RestBackground(name: name, asset: path);
        }),
      ];
    } catch (_) {
      // 扫描失败时使用空列表（仅随机选项）
      restBackgrounds = const [
        RestBackground(name: '随机', asset: 'random', isRandom: true),
      ];
    }
  }

  /// 设置休息界面插画
  Future<void> setRestBackground(String value) async {
    if (value == _restBackground || value.isEmpty) return;
    _restBackground = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_restBackgroundKey, value);
  }

  Future<void> setSpecifiedBackground(String asset) async {
    if (asset.isEmpty || asset == 'random') return;
    _specifiedBackground = asset;
    _restBackground = 'specified';
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_specifiedBgKey, asset);
    await prefs.setString(_restBackgroundKey, 'specified');
  }

  /// 切换某张图是否参与随机池
  Future<void> toggleRandomBgPool(String asset) async {
    if (asset.isEmpty || asset == 'random') return;
    if (_randomBgExclude.contains(asset)) {
      _randomBgExclude.remove(asset);
    } else {
      _randomBgExclude.add(asset);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    final excludedAssets = _randomBgExclude.toList()..sort();
    await prefs.setStringList(_randomBgExcludeKey, excludedAssets);
    await prefs.remove(_legacyRandomBgExcludeKey);
  }

  /// 某张图是否参与随机
  bool isInRandomPool(String asset) => !_randomBgExclude.contains(asset);

  Future<void> _loadRandomBgExclude(SharedPreferences prefs) async {
    final saved =
        prefs.getStringList(_randomBgExcludeKey) ??
        prefs.getStringList(_legacyRandomBgExcludeKey) ??
        const <String>[];
    final availableAssets = restBackgrounds
        .where((background) => !background.isRandom)
        .map((background) => background.asset)
        .toSet();
    _randomBgExclude = saved
        .where((asset) => availableAssets.contains(asset))
        .toSet();

    if (prefs.containsKey(_legacyRandomBgExcludeKey)) {
      final excludedAssets = _randomBgExclude.toList()..sort();
      await prefs.setStringList(_randomBgExcludeKey, excludedAssets);
      await prefs.remove(_legacyRandomBgExcludeKey);
    }
  }

  /// 设置开机自启，返回是否成功。以 setEnabled 的注册表写入结果为准，
  /// 不再用 isEnabled 回读确认 —— 否则一旦回读失败，开关就卡死在原状态。
  Future<bool> setAutoStart(bool enabled) async {
    // 开机自启为固定行为，忽略历史调用方传入的关闭值。
    const targetEnabled = true;
    if (_autoStart == targetEnabled && StartupService.instance.isEnabled) {
      return true;
    }
    final success = await StartupService.instance.setEnabled(targetEnabled);
    if (success) {
      _autoStart = targetEnabled;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_autoStartKey, targetEnabled);
      notifyListeners();
    }
    return success;
  }

  Future<void> setShowTray(bool enabled) async {
    if (_showTray == enabled) return;
    _showTray = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showTrayKey, enabled);
  }

  Future<void> setSearchHintText(String value) async {
    final normalized = value.trim();
    final next = normalized.isEmpty ? defaultSearchHintText : normalized;
    if (_searchHintText == next) return;
    _searchHintText = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_searchHintTextKey, next);
  }

  Future<void> setCloudSyncIntervalMinutes(int value) async {
    final normalized = _normalizeSyncInterval(value);
    if (_cloudSyncIntervalMinutes == normalized) return;
    _cloudSyncIntervalMinutes = normalized;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_cloudSyncIntervalKey, normalized);
  }

  /// 恢复应用设置默认值，并同步持久化与系统注册项。
  Future<void> resetDefaults() async {
    await setClipboardBehavior(ClipboardClickBehavior.pasteAndCopy);
    await setNoteBehavior(NoteClickBehavior.pasteAndCopy);
    await setClipboardMaxCount(defaultClipboardMaxCount);
    await setFolderSearchDepth(defaultFolderSearchDepth);
    await resetToggleHotKey();
    await setRestBackground('random');
    _randomBgExclude = {};
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_specifiedBgKey);
    await prefs.remove(_randomBgExcludeKey);
    await prefs.remove(_legacyRandomBgExcludeKey);
    await setShowTray(true);
    await setSearchHintText(defaultSearchHintText);
    await setCloudSyncIntervalMinutes(defaultCloudSyncIntervalMinutes);
    await setAutoStart(true);
    notifyListeners();
  }

  static int _normalizeSyncInterval(int value) {
    final clamped = value.clamp(
      minCloudSyncIntervalMinutes,
      maxCloudSyncIntervalMinutes,
    );
    final steps =
        ((clamped - minCloudSyncIntervalMinutes) / cloudSyncIntervalStep)
            .round();
    return minCloudSyncIntervalMinutes + steps * cloudSyncIntervalStep;
  }

  /// 临时挂起全局热键（录制快捷键时调用，避免热键拦截按键）
  Future<void> suspendToggleHotKey() async {
    if (_isSuspended || _registeredHotKey == null) return;
    await hotKeyManager.unregister(_registeredHotKey!);
    _registeredHotKey = null;
    _isSuspended = true;
  }

  /// 恢复挂起的全局热键
  Future<void> resumeToggleHotKey() async {
    if (!_isSuspended) return;
    await _reRegisterHotKey();
    _isSuspended = false;
  }

  /// 初始化时注册全局热键
  Future<void> registerToggleHotKey() async {
    await _reRegisterHotKey();
  }

  Future<void> _reRegisterHotKey() async {
    if (_registeredHotKey != null) {
      await hotKeyManager.unregister(_registeredHotKey!);
      _registeredHotKey = null;
    }
    final hotKey = HotKeyHelper.parse(_toggleHotKey);
    if (hotKey == null) return;
    await hotKeyManager.register(
      hotKey,
      keyDownHandler: (_) => toggleWindowCallback?.call(),
    );
    _registeredHotKey = hotKey;
  }
}
