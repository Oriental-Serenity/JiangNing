import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 最近打开的软件/插件项
class AppItem {
  final String name;
  final String lastOpen;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;

  const AppItem({
    required this.name,
    required this.lastOpen,
    required this.icon,
    required this.iconBg,
    this.iconColor = Colors.white,
  });
}

/// 任务清单项
class TaskItem {
  final String title;
  final String date;
  final bool completed;
  final String? note;

  const TaskItem({
    required this.title,
    required this.date,
    this.completed = false,
    this.note,
  });

  TaskItem copyWith({bool? completed}) {
    return TaskItem(
      title: title,
      date: date,
      completed: completed ?? this.completed,
      note: note,
    );
  }
}

/// 其他定制UI功能项
class CustomFeatureItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;

  const CustomFeatureItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    this.iconColor = Colors.white,
  });
}

/// 模拟数据
class MockData {
  static List<AppItem> recentApps = [
    AppItem(
      name: 'Visual Studio Code',
      lastOpen: '3 小时前',
      icon: Icons.code,
      iconBg: const Color(0xFF2C8CFF),
    ),
    AppItem(
      name: 'Figma',
      lastOpen: '5 小时前',
      icon: Icons.auto_awesome,
      iconBg: const Color(0xFFFF6B6B),
    ),
    AppItem(
      name: 'Google Chrome',
      lastOpen: '6 小时前',
      icon: Icons.public,
      iconBg: const Color(0xFF4CAF50),
    ),
    AppItem(
      name: 'GitHub',
      lastOpen: '1 天前',
      icon: Icons.account_tree,
      iconBg: const Color(0xFF2C3E50),
    ),
    AppItem(
      name: 'Photoshop',
      lastOpen: '1 天前',
      icon: Icons.photo_size_select_large,
      iconBg: const Color(0xFF001E36),
    ),
    AppItem(
      name: '微信开发者工具',
      lastOpen: '1 天前',
      icon: Icons.chat,
      iconBg: const Color(0xFF07C160),
    ),
    AppItem(
      name: '翻译插件',
      lastOpen: '2 天前',
      icon: Icons.translate,
      iconBg: AppTheme.accentPurple,
    ),
    AppItem(
      name: '代码片段管理',
      lastOpen: '3 天前',
      icon: Icons.data_object,
      iconBg: AppTheme.accentBlue,
    ),
  ];

  static List<TaskItem> tasks = [
    TaskItem(
      title: '阅读一页书',
      date: '今天',
      completed: false,
    ),
    TaskItem(
      title: '运行1分钟',
      date: '今天',
      completed: false,
    ),
    TaskItem(
      title: '整理桌面文件',
      date: '昨天',
      completed: true,
    ),
  ];

  static List<CustomFeatureItem> customFeatures = [
    CustomFeatureItem(
      title: '主题风格',
      subtitle: '浅色 / 深色 / 自动',
      icon: Icons.palette,
      iconBg: const Color(0xFFE8F0FE),
      iconColor: AppTheme.accentBlue,
    ),
    CustomFeatureItem(
      title: '界面布局',
      subtitle: '分栏 / 侧边栏 / 全屏',
      icon: Icons.dashboard,
      iconBg: const Color(0xFFF3E8FE),
      iconColor: AppTheme.accentPurple,
    ),
    CustomFeatureItem(
      title: '图标样式',
      subtitle: '默认 / 线性 / 彩色',
      icon: Icons.image,
      iconBg: const Color(0xFFE8F8F0),
      iconColor: AppTheme.accentGreen,
    ),
    CustomFeatureItem(
      title: '功能模块',
      subtitle: '显示 / 隐藏 / 排序',
      icon: Icons.settings_suggest,
      iconBg: const Color(0xFFFFF3E8),
      iconColor: AppTheme.accentOrange,
    ),
  ];
}



