import 'package:flutter/material.dart';

/// 笔记颜色标签
class NoteColors {
  static const List<Color> palette = [
    Color(0xFFFFF3E0), // 橙
    Color(0xFFE8F5E9), // 绿
    Color(0xFFE3F2FD), // 蓝
    Color(0xFFF3E5F5), // 紫
    Color(0xFFFFEBEE), // 红
    Color(0xFFFFFDE7), // 黄
  ];

  static const List<Color> dotColors = [
    Color(0xFFFF9800),
    Color(0xFF4CAF50),
    Color(0xFF2196F3),
    Color(0xFF9C27B0),
    Color(0xFFE91E63),
    Color(0xFFFFC107),
  ];
}

/// 笔记条目
class NoteItem {
  final String id;
  String title;
  String content;
  final DateTime createdAt;
  DateTime updatedAt;
  bool pinned;
  int colorTag; // 0-5，对应 NoteColors.palette
  bool deleted;
  /// 使用次数（enter上屏/复制时累加）
  int useCount;
  /// 最近使用时间（从未使用为 null）
  DateTime? lastUsedAt;

  NoteItem({
    required this.id,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    this.pinned = false,
    this.colorTag = 0,
    this.deleted = false,
    this.useCount = 0,
    this.lastUsedAt,
  });

  factory NoteItem.create(String title, {String content = ''}) {
    final now = DateTime.now();
    return NoteItem(
      id: '${now.millisecondsSinceEpoch}_${title.hashCode.toRadixString(16)}',
      title: title.trim(),
      content: content.trim(),
      createdAt: now,
      updatedAt: now,
    );
  }

  /// 显示用标题：有标题用标题，无标题取内容前20字
  String get displayTitle {
    if (title.isNotEmpty) return title;
    return content.length > 20 ? '${content.substring(0, 20)}…' : content;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'pinned': pinned,
        'colorTag': colorTag,
        'deleted': deleted,
        'useCount': useCount,
        'lastUsedAt': lastUsedAt?.toIso8601String(),
      };

  factory NoteItem.fromJson(Map<String, dynamic> json) => NoteItem(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        content: json['content'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        pinned: json['pinned'] as bool? ?? false,
        colorTag: json['colorTag'] as int? ?? 0,
        deleted: json['deleted'] as bool? ?? false,
        useCount: json['useCount'] as int? ?? 0,
        lastUsedAt: json['lastUsedAt'] != null
            ? DateTime.tryParse(json['lastUsedAt'] as String)
            : null,
      );
}
