import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 主题模式
enum ThemeModeOption { light, dark, system }

/// 主题服务 - 管理主题切换与持久化
class ThemeService extends ChangeNotifier {
  ThemeService._();
  static final ThemeService instance = ThemeService._();

  static const String _key = 'theme_mode';

  ThemeModeOption _mode = ThemeModeOption.system;
  bool _forceLight = false;
  ThemeModeOption get mode => _mode;

  /// 移动端固定亮色，不改写用户在桌面端保存的主题设置。
  void setMobileLightMode(bool enabled) {
    _forceLight = enabled;
    if (enabled) notifyListeners();
  }

  /// 当前实际亮度（跟随系统时返回系统亮度）
  Brightness get brightness {
    switch (_mode) {
      case ThemeModeOption.light:
        return Brightness.light;
      case ThemeModeOption.dark:
        return Brightness.dark;
      case ThemeModeOption.system:
        return WidgetsBinding.instance.platformDispatcher.platformBrightness;
    }
  }

  bool get isDark => !_forceLight && brightness == Brightness.dark;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    _mode = ThemeModeOption.system;
    if (saved != null) {
      _mode = ThemeModeOption.values.firstWhere(
        (e) => e.name == saved,
        orElse: () => ThemeModeOption.system,
      );
    }
    // 监听系统主题变化
    WidgetsBinding.instance.platformDispatcher.onPlatformBrightnessChanged =
        () {
          if (_mode == ThemeModeOption.system) {
            notifyListeners();
          }
        };
    notifyListeners();
  }

  Future<void> setMode(ThemeModeOption mode) async {
    _mode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.name);
  }

  /// 切换浅色/深色（不包含跟随系统）
  Future<void> toggle() async {
    await setMode(isDark ? ThemeModeOption.light : ThemeModeOption.dark);
  }
}
