import 'package:flutter/material.dart';

import '../services/theme_service.dart';

/// 笔记颜色（与桌面端一致，深色模式自动加深）
List<Color> noteColors() => ThemeService.instance.isDark
    ? const [
        Color(0xFF3E2723), Color(0xFF1B3A2F), Color(0xFF1A2A4A),
        Color(0xFF2D1B3D), Color(0xFF3D1B24), Color(0xFF3D3518),
      ]
    : const [
        Color(0xFFFFF3E0), Color(0xFFE8F5E9), Color(0xFFE3F2FD),
        Color(0xFFF3E5F5), Color(0xFFFFEBEE), Color(0xFFFFFDE7),
      ];

/// 笔记/分组颜色标签圆点色（0-5）
const List<Color> noteDotColors = [
  Color(0xFFFF9800), Color(0xFF4CAF50), Color(0xFF2196F3),
  Color(0xFF9C27B0), Color(0xFFE91E63), Color(0xFFFFC107),
];
