import 'package:flutter/material.dart';

import '../../models/search_item.dart';
import '../search_provider.dart';
import '../task_service.dart';

/// 创建待办提供者
/// 当搜索无匹配结果时，提供"创建待办[xxx]"入口，点击后直接将搜索内容添加为待办任务
class CreateTaskProvider implements SearchProvider {
  CreateTaskProvider._();
  static final CreateTaskProvider instance = CreateTaskProvider._();

  @override
  String get id => 'task';

  @override
  bool ready = false;

  @override
  List<SearchItem> get indexedItems => const [];

  @override
  Future<void> init() async {
    ready = true;
  }

  @override
  List<SearchItem> search(String keyword) {
    final kw = keyword.trim();
    if (kw.isEmpty) return [];

    return [
      SearchItem(
        id: 'task:$kw',
        title: '创建待办 "$kw"',
        subtitle: '添加到待办事项',
        category: SearchCategory.task,
        icon: Icons.add_task,
        iconBg: const Color(0xFFFF6B6B),
        target: kw,
      ),
    ];
  }

  @override
  Future<void> activate(SearchItem item) async {
    final content = item.target;
    if (content == null || content.isEmpty) return;
    try {
      await TaskService.instance.add(content);
    } catch (_) {
      // 创建失败静默处理
    }
  }
}
