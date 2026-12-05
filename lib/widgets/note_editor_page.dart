import 'dart:async';

import 'package:flutter/material.dart';

import '../models/note_collection.dart';
import '../services/note_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'note_colors.dart';


/// 新建 / 编辑笔记页（自动保存 + 颜色 / 置顶 / 分组）
class NoteEditorPage extends StatefulWidget {
  const NoteEditorPage({super.key, this.note, this.initialGroupId});

  final NoteCollection? note;

  /// 新建时的默认分组（编辑已有笔记时以 note.groupId 为准）
  final int? initialGroupId;

  @override
  State<NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<NoteEditorPage> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _contentCtrl;
  NoteCollection? _note;
  int _colorTag = 0;
  bool _pinned = false;
  int? _groupId;
  Timer? _debounce;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _note = widget.note;
    _titleCtrl = TextEditingController(text: _note?.title ?? '');
    _contentCtrl = TextEditingController(text: _note?.content ?? '');
    _colorTag = _note?.colorTag ?? 0;
    _pinned = _note?.pinned ?? false;
    _groupId = _note?.groupId ?? widget.initialGroupId;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  void _scheduleSave() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), _save);
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    final content = _contentCtrl.text.trim();
    if (_note == null && title.isEmpty && content.isEmpty) return;
    if (_saving) return;
    setState(() => _saving = true);
    final service = NoteService.instance;
    try {
      if (_note == null) {
        _note = await service.add(
          title,
          content: content,
          groupId: _groupId,
          colorTag: _colorTag,
        );
      } else {
        await service.updateNote(
          _note!.id,
          title: title,
          content: content,
          groupId: _groupId,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickGroup() async {
    final service = NoteService.instance;
    final groups = service.groups;
    final selected = await showModalBottomSheet<int?>(
      context: context,
      backgroundColor: AppColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 6),
              child: Text(
                '所属分组',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            ListTile(
              title: Text(
                '未分类',
                style: TextStyle(fontSize: 15, color: AppTheme.textPrimary),
              ),
              trailing: _groupId == null
                  ? const Icon(
                      Icons.check_circle,
                      size: 20,
                      color: AppTheme.accentBlue,
                    )
                  : null,
              onTap: () => Navigator.of(context).pop<int?>(null),
            ),
            ...groups.map((group) {
              return ListTile(
                title: Text(
                  group.name,
                  style: TextStyle(
                    fontSize: 15,
                    color: AppTheme.textPrimary,
                  ),
                ),
                trailing: _groupId == group.id
                    ? const Icon(
                        Icons.check_circle,
                        size: 20,
                        color: AppTheme.accentBlue,
                      )
                    : null,
                onTap: () => Navigator.of(context).pop<int?>(group.id),
              );
            }),
          ],
        ),
      ),
    );
    if (mounted && selected != _groupId) {
      setState(() => _groupId = selected);
      _scheduleSave();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isNarrow = size.width < 640;
    final radius = isNarrow ? 24.0 : 20.0;
    // 统一以弹窗形式呈现：手机端接近满屏、桌面端固定宽度。
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 标题栏：关闭 + 保存
        Padding(
          padding: EdgeInsets.fromLTRB(8, 8, 8, 4),
          child: Row(
            children: [
              IconButton(
                icon: Icon(Icons.close, size: 22, color: AppColors.textSecondary),
                onPressed: () async {
                  await _save();
                  if (mounted) Navigator.of(context).pop();
                },
              ),
              Expanded(
                child: Text(
                  _note == null ? '新建笔记' : '编辑笔记',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              GestureDetector(
                onTap: _saving
                    ? null
                    : () async {
                        await _save();
                        if (mounted) Navigator.of(context).pop();
                      },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: AppTheme.gradientPurple,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text(
                          '保存',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                        ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: _titleCtrl,
            onChanged: (_) => _scheduleSave(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: '标题',
              hintStyle: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textHint,
              ),
              filled: true,
              fillColor: AppColors.cardBg,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Flexible(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _contentCtrl,
              onChanged: (_) => _scheduleSave(),
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              keyboardType: TextInputType.multiline,
              style: TextStyle(
                fontSize: 15,
                color: AppTheme.textPrimary,
                height: 1.6,
              ),
              decoration: InputDecoration(
                hintText: '开始记录…',
                hintStyle: TextStyle(fontSize: 15, color: AppColors.textHint),
                filled: true,
                fillColor: AppColors.cardBg,
                contentPadding: const EdgeInsets.all(16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
        _buildToolbar(isNarrow: isNarrow),
      ],
    );

    return Center(
      child: Material(
        color: Colors.transparent,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Container(
            width: isNarrow ? size.width - 16 : 560,
            height: isNarrow ? size.height * 0.9 : size.height * 0.7,
            color: AppColors.pageBg,
            child: body,
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar({required bool isNarrow}) {
    return SafeArea(
      top: false,
      minimum: EdgeInsets.fromLTRB(isNarrow ? 16 : 20, 0, isNarrow ? 16 : 20, isNarrow ? 12 : 16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.cardBgSoft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            ...List.generate(6, (index) {
              return GestureDetector(
                onTap: () {
                  setState(() => _colorTag = index);
                  _scheduleSave();
                  if (_note != null) {
                    NoteService.instance.setColor(_note!.id, index);
                  }
                },
                child: Container(
                  width: 26,
                  height: 26,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: noteDotColors[index],
                    shape: BoxShape.circle,
                    border: _colorTag == index
                        ? Border.all(color: AppColors.cardBg, width: 2)
                        : null,
                  ),
                  child: _colorTag == index
                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                      : null,
                ),
              );
            }),
            const Spacer(),
            GestureDetector(
              onTap: () {
                setState(() => _pinned = !_pinned);
                _scheduleSave();
                if (_note != null) {
                  NoteService.instance.togglePin(_note!.id);
                }
              },
              child: Icon(
                _pinned ? Icons.push_pin : Icons.push_pin_outlined,
                size: 22,
                color: _pinned
                    ? AppTheme.accentOrange
                    : AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: _pickGroup,
              child: Icon(
                Icons.folder_outlined,
                size: 22,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
