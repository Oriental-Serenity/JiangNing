import 'package:flutter/material.dart';

import '../services/theme_service.dart';

/// 动态颜色 - 根据当前主题自动切换浅色/深色
class AppColors {
  static bool get _isDark => ThemeService.instance.isDark;

  // 页面背景
  static Color get pageBg =>
      _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4FA);

  // 卡片背景
  static Color get cardBg => _isDark ? const Color(0xFF262626) : Colors.white;

  // 次级卡片/输入框背景
  static Color get cardBgSoft =>
      _isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF5F7FA);

  // 左侧导航背景
  static Color get navBg => _isDark ? const Color(0xFF191919) : Colors.white;

  // 文字
  static Color get textPrimary =>
      _isDark ? const Color(0xFFF5F5F5) : const Color(0xFF202124);
  static Color get textSecondary =>
      _isDark ? const Color(0xFF999999) : const Color(0xFF7F8C9B);
  static Color get textHint =>
      _isDark ? const Color(0xFF666666) : const Color(0xFFB0BEC5);

  // 输入框
  static Color get inputBg =>
      _isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF5F7FA);

  // 选中/高亮背景
  static Color get selectedBg =>
      _isDark ? const Color(0xFF333333) : const Color(0xFFE8EAED);

  // 应用项目键盘选中背景
  static Color get appItemSelectedBg =>
      _isDark ? const Color(0xFF263D5C) : const Color(0xFFDCEBFF);

  // 分割线（极淡）
  static Color get divider =>
      _isDark ? const Color(0xFF2E2E2E) : const Color(0xFFF0F2F5);

  // 主色
  static const Color primary = Color(0xFF4776E6);
  static const Color accentBlue = Color(0xFF4776E6);
  static const Color accentGreen = Color(0xFF2ECC71);
  static const Color accentOrange = Color(0xFFFF8C42);
  static const Color accentPink = Color(0xFFFF6B9D);
  static const Color accentPurple = Color(0xFF9B59B6);
  static const Color accentCyan = Color(0xFF4ECDC4);
  static const Color accentYellow = Color(0xFFFFD93D);

  // 危险色
  static const Color danger = Color(0xFFFF5252);
}
