import 'package:flutter/material.dart';

/// 搜索结果分类
enum SearchCategory {
  app, // 已安装应用
  setting, // 系统设置
  folder, // 文件资源管理器
  command, // 内置命令
  web, // 网页搜索兜底
  task, // 创建待办
  note, // 笔记
}

/// 统一搜索结果项
/// 所有搜索提供者（应用/设置/文件夹/命令）都返回此模型
class SearchItem {
  /// 唯一标识（providerId + 原始id）
  final String id;

  /// 主标题（显示名称）
  final String title;

  /// 副标题（路径/描述/提示）
  final String subtitle;

  /// 分类
  final SearchCategory category;

  /// 图标（可选，为空时使用分类默认图标）
  final IconData? icon;

  /// 图标背景色（多巴胺配色，为空时按分类取默认色）
  final Color? iconBg;

  /// 图标前景色
  final Color iconColor;

  /// 应用快捷方式路径（仅 app 类使用）
  final String? lnkPath;

  /// Windows 原生图标来源路径（例如 System32 中的可执行文件）
  final String? iconPath;

  /// 目标路径 / URI（folder 用文件路径，setting 用 ms-settings: URI）
  final String? target;

  /// 附加元数据（command 类存放动作标识等）
  final Map<String, dynamic>? metadata;

  /// 可搜索标签（如拼音首字母、拼音全拼等，用于扩展匹配）
  final List<String> searchTags;

  /// 匹配优先级分数（>0 时覆盖默认评分，用于别名匹配等高优先级场景）
  final int matchScore;

  const SearchItem({
    required this.id,
    required this.title,
    this.subtitle = '',
    required this.category,
    this.icon,
    this.iconBg,
    this.iconColor = Colors.white,
    this.lnkPath,
    this.iconPath,
    this.target,
    this.metadata,
    this.searchTags = const [],
    this.matchScore = 0,
  });

  /// 分类对应的默认图标
  IconData get defaultIcon {
    switch (category) {
      case SearchCategory.app:
        return Icons.apps;
      case SearchCategory.setting:
        return Icons.settings;
      case SearchCategory.folder:
        return Icons.folder;
      case SearchCategory.command:
        return Icons.terminal;
      case SearchCategory.web:
        return Icons.public;
      case SearchCategory.task:
        return Icons.add_task;
      case SearchCategory.note:
        return Icons.notes;
    }
  }

  /// 分类对应的默认多巴胺背景色
  Color get defaultIconBg {
    switch (category) {
      case SearchCategory.app:
        return const Color(0xFF5B8DEF);
      case SearchCategory.setting:
        return const Color(0xFFFF8C42);
      case SearchCategory.folder:
        return const Color(0xFF4ECDC4);
      case SearchCategory.command:
        return const Color(0xFF9B59B6);
      case SearchCategory.web:
        return const Color(0xFF2ECC71);
      case SearchCategory.task:
        return const Color(0xFFFF6B6B);
      case SearchCategory.note:
        return const Color(0xFF9B59B6);
    }
  }

  /// 实际使用的图标（自定义优先，否则分类默认）
  IconData get effectiveIcon => icon ?? defaultIcon;

  /// 实际使用的背景色
  Color get effectiveIconBg => iconBg ?? defaultIconBg;

  /// 分类显示名
  String get categoryLabel {
    switch (category) {
      case SearchCategory.app:
        return '应用';
      case SearchCategory.setting:
        return '设置';
      case SearchCategory.folder:
        return '文件夹';
      case SearchCategory.command:
        return '命令';
      case SearchCategory.web:
        return '网页';
      case SearchCategory.task:
        return '待办';
      case SearchCategory.note:
        return '笔记';
    }
  }
}
