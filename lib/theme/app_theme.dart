import 'package:flutter/material.dart';

import '../services/theme_service.dart';

/// 应用主题配色 - 亮色 + 深色自适应（动态色为 getter，随主题切换实时变化）
class AppTheme {
  static bool get _isDark => ThemeService.instance.isDark;

  // 背景
  static Color get bgStart =>
      _isDark ? const Color(0xFF1A1B2E) : const Color(0xFFEFF4FF);
  static Color get bgEnd =>
      _isDark ? const Color(0xFF1E1E2E) : const Color(0xFFF7F0FF);

  // 卡片
  static Color get cardBg => _isDark ? const Color(0xFF262626) : Colors.white;
  static Color get cardBgSoft =>
      _isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF5F8FF);

  // 图标容器浅色背景（深色模式用低饱和深色调）
  static Color get iconBgBlue =>
      _isDark ? const Color(0xFF2A3548) : const Color(0xFFE8F0FE);
  static Color get iconBgOrange =>
      _isDark ? const Color(0xFF3A2E24) : const Color(0xFFFFF3E8);
  static Color get iconBgPurple =>
      _isDark ? const Color(0xFF332A3E) : const Color(0xFFF3E8FF);
  static Color get iconBgGreen =>
      _isDark ? const Color(0xFF24332A) : const Color(0xFFE8F8F0);
  static Color get iconBgGray =>
      _isDark ? const Color(0xFF2E2E2E) : const Color(0xFFF0F2F5);

  // 文字
  static Color get textPrimary =>
      _isDark ? const Color(0xFFF5F5F5) : const Color(0xFF2C3E50);
  static Color get textSecondary =>
      _isDark ? const Color(0xFF999999) : const Color(0xFF7F8C9B);
  static Color get textHint =>
      _isDark ? const Color(0xFF666666) : const Color(0xFFB0BEC5);

  // 主色
  static const Color primary = Color(0xFF4A90D9);

  // 强调色（品牌色，深浅通用）
  static const Color accentOrange = Color(0xFFFF8C42);
  static const Color accentPurple = Color(0xFF9B59B6);
  static const Color accentBlue = Color(0xFF4776E6);
  static const Color accentGreen = Color(0xFF2ECC71);
  static const Color accentCyan = Color(0xFF4ECDC4);
  static const Color accentPink = Color(0xFFFF6B9D);
  static const Color accentYellow = Color(0xFFFFD93D);

  // 渐变（品牌渐变，深浅通用）
  static const Gradient gradientBlue = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6B9BFF), Color(0xFF8B7BFF)],
  );
  static const Gradient gradientPurple = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFB06AB3), Color(0xFF9B59B6)],
  );
  static const Gradient gradientGreen = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF43E97B), Color(0xFF38F9D7)],
  );
  static const Gradient gradientOrange = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF9A56), Color(0xFFFF6B6B)],
  );

  // 开关
  static const Color switchOn = Color(0xFF4A90D9);
  static Color get switchOff =>
      _isDark ? const Color(0xFF3A3A3A) : const Color(0xFFE0E6ED);

  // 阴影
  static List<BoxShadow> get cardShadow => _isDark
      ? [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ]
      : [
          BoxShadow(
            color: const Color(0xFF5A6A8A).withValues(alpha: 0.08),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ];

  static List<BoxShadow> get softShadow => _isDark
      ? [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ]
      : [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ];

  // 圆角
  static const double radiusSm = 12.0;
  static const double radiusMd = 18.0;
  static const double radiusLg = 24.0;
  static const double radiusXl = 32.0;

  // 间距
  static const double gapXs = 6.0;
  static const double gapSm = 12.0;
  static const double gapMd = 20.0;
  static const double gapLg = 32.0;

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: Colors.transparent,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.light,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: Colors.black.withValues(alpha: 0.28),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusLg)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? accentBlue : switchOff,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? accentBlue.withValues(alpha: 0.35)
              : switchOff.withValues(alpha: 0.65),
        ),
      ),
      fontFamily: 'MiSans',
      textTheme: TextTheme(
        headlineLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          color: textPrimary,
          height: 1.3,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          height: 1.3,
        ),
        titleMedium: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          height: 1.3,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: textPrimary,
          height: 1.4,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: textSecondary,
          height: 1.4,
        ),
        bodySmall: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: textHint,
          height: 1.3,
        ),
      ),
    );
  }

  // ==================== 深色主题 ====================

  static const Color darkBg = Color(0xFF1E1E1E);
  static const Color darkCard = Color(0xFF262626);
  static const Color darkTextPrimary = Color(0xFFF5F5F5);
  static const Color darkTextSecondary = Color(0xFF999999);
  static const Color darkTextHint = Color(0xFF666666);

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: Colors.transparent,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.dark,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: darkTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: Colors.black.withValues(alpha: 0.55),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusLg)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? accentBlue : switchOff,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? accentBlue.withValues(alpha: 0.4)
              : switchOff.withValues(alpha: 0.7),
        ),
      ),
      fontFamily: 'MiSans',
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          color: darkTextPrimary,
          height: 1.3,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: darkTextPrimary,
          height: 1.3,
        ),
        titleMedium: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: darkTextPrimary,
          height: 1.3,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: darkTextPrimary,
          height: 1.4,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: darkTextSecondary,
          height: 1.4,
        ),
        bodySmall: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: darkTextHint,
          height: 1.3,
        ),
      ),
    );
  }
}
