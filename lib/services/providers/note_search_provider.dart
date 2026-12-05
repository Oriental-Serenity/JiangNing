import 'package:flutter/material.dart';
import 'package:lpinyin/lpinyin.dart';

import '../../models/search_item.dart';
import '../search_provider.dart';
import '../note_service.dart';
import '../background_paste_service.dart';
import '../app_launcher_service.dart';

/// 笔记图标背景色（与 note_section.dart 的 _noteDotColors 一致）
const List<Color> _noteIconColors = [
  Color(0xFFFF9800),
  Color(0xFF4CAF50),
  Color(0xFF2196F3),
  Color(0xFF9C27B0),
  Color(0xFFE91E63),
  Color(0xFFFFC107),
];

/// 笔记搜索提供者
/// 支持中文标题、拼音首字母（mm）、拼音全拼（mima）匹配
/// enter 时复制内容到剪贴板并填充到唤起之前的输入框
class NoteSearchProvider implements SearchProvider {
  NoteSearchProvider._();
  static final NoteSearchProvider instance = NoteSearchProvider._();

  @override
  String get id => 'note';

  @override
  bool ready = false;

  @override
  Future<void> init() async {
    ready = true;
  }

  @override
  List<SearchItem> search(String keyword) {
    final kw = keyword.trim().toLowerCase();
    if (kw.isEmpty) return [];

    final notes = NoteService.instance.notes;
    final results = <SearchItem>[];
    final seen = <int>{};

    for (final note in notes) {
      final title = note.displayTitle;
      final titleLower = title.toLowerCase();

      // 拼音首字母，如 "密码" -> "mm"
      final pinyinInitials = PinyinHelper.getShortPinyin(title).toLowerCase();
      // 拼音全拼（去空格），如 "密码" -> "mima"
      final pinyinFull = PinyinHelper.getPinyin(
        title,
        format: PinyinFormat.WITHOUT_TONE,
      ).replaceAll(' ', '').toLowerCase();

      bool matched = false;

      // 1. 中文标题直接匹配
      if (titleLower.contains(kw)) matched = true;

      // 2. 拼音首字母匹配
      if (!matched &&
          pinyinInitials.isNotEmpty &&
          pinyinInitials.contains(kw)) {
        matched = true;
      }

      // 3. 拼音全拼匹配（短关键词<=2只做前缀匹配）
      if (!matched && pinyinFull.isNotEmpty) {
        final fullMatch = kw.length <= 2
            ? pinyinFull.startsWith(kw)
            : pinyinFull.contains(kw);
        if (fullMatch) matched = true;
      }

      if (matched && seen.add(note.id)) {
        final contentPreview = note.content.isNotEmpty
            ? (note.content.length > 40
                  ? '${note.content.substring(0, 40)}…'
                  : note.content)
            : '无内容';
        results.add(
          SearchItem(
            id: 'note:${note.id}',
            title: title,
            subtitle: '笔记 · $contentPreview · ${_formatTime(note.updatedAt)}',
            category: SearchCategory.note,
            icon: Icons.notes,
            iconBg:
                _noteIconColors[note.colorTag.clamp(
                  0,
                  _noteIconColors.length - 1,
                )],
            target: note.content.isNotEmpty ? note.content : note.title,
            metadata: {'noteId': note.id},
            searchTags: [
              titleLower,
              if (pinyinInitials.isNotEmpty) pinyinInitials,
              if (pinyinFull.isNotEmpty) pinyinFull,
            ],
          ),
        );
      }
    }

    return results;
  }

  @override
  Future<void> activate(SearchItem item) async {
    final content = item.target;
    if (content == null || content.isEmpty) return;

    // 0. 记录使用次数+最近使用时间，用于高频排序
    final noteId = item.metadata?['noteId'];
    if (noteId != null) {
      await NoteService.instance.recordUse(
        noteId is int ? noteId : int.tryParse(noteId.toString()) ?? 0,
      );
    }

    // 1. 加入最近使用
    await AppLauncherService.instance.addToRecent(item);

    // 2. 复制并上屏到前台输入框
    await BackgroundPasteService.instance.copyAndPaste(content);
  }

  @override
  List<SearchItem> get indexedItems => NoteService.instance.notes
      .map(
        (note) => SearchItem(
          id: 'note:${note.id}',
          title: note.displayTitle,
          subtitle: note.content.isEmpty ? '无内容' : note.content,
          category: SearchCategory.note,
          icon: Icons.notes,
          iconBg:
              _noteIconColors[note.colorTag.clamp(
                0,
                _noteIconColors.length - 1,
              )],
        ),
      )
      .toList(growable: false);

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
    if (diff.inHours < 24) return '${diff.inHours}小时前';
    if (diff.inDays < 7) return '${diff.inDays}天前';
    return '${time.month}月${time.day}日';
  }
}
