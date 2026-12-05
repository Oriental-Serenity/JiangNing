import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../models/note_collection.dart';
import '../models/note_group.dart';
import '../services/note_service.dart';
import '../services/theme_service.dart';
import '../services/app_settings_service.dart';
import '../services/background_paste_service.dart';
import 'note_editor_page.dart';
import 'toast_overlay.dart';

/// 笔记颜色（暗色模式自动加深）
List<Color> get _noteColors => ThemeService.instance.isDark
    ? const [
        Color(0xFF3E2723), Color(0xFF1B3A2F), Color(0xFF1A2A4A),
        Color(0xFF2D1B3D), Color(0xFF3D1B24), Color(0xFF3D3518),
      ]
    : const [
        Color(0xFFFFF3E0), Color(0xFFE8F5E9), Color(0xFFE3F2FD),
        Color(0xFFF3E5F5), Color(0xFFFFEBEE), Color(0xFFFFFDE7),
      ];
const List<Color> _noteDotColors = [
  Color(0xFFFF9800), Color(0xFF4CAF50), Color(0xFF2196F3),
  Color(0xFF9C27B0), Color(0xFFE91E63), Color(0xFFFFC107),
];


/// 笔记界面 - 支持分组/排序/拖动
class NoteSection extends StatefulWidget {
  const NoteSection({super.key});

  @override
  State<NoteSection> createState() => _NoteSectionState();
}

class _NoteSectionState extends State<NoteSection> {
  bool _showTrash = false;
  bool _multiSelectMode = false;
  final Set<int> _selectedIds = {};

  void _enterMultiSelect(int id) {
    setState(() {
      _multiSelectMode = true;
      _selectedIds
        ..clear()
        ..add(id);
    });
  }

  void _exitMultiSelect() {
    setState(() {
      _multiSelectMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleSelect(int id) {
    setState(() {
      if (!_selectedIds.remove(id)) _selectedIds.add(id);
    });
  }

  void _selectAll(List<NoteCollection> notes) {
    setState(() {
      _selectedIds
        ..clear()
        ..addAll(notes.map((n) => n.id));
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NoteService.instance,
      builder: (context, _) {
        final service = NoteService.instance;
        return PopScope(
          canPop: !_multiSelectMode,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_multiSelectMode) _exitMultiSelect();
          },
          child: Container(
          margin: const EdgeInsets.only(top: 4),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildGroupBar(service),
              const SizedBox(height: 10),
              _buildTopBar(service),
              if (_multiSelectMode) ...[
                const SizedBox(height: 8),
                _buildBatchBar(service),
              ],
              const SizedBox(height: 8),
              Expanded(child: _showTrash ? _buildTrashList(service) : _buildNoteList(service)),
            ],
          ),
        ),
        );
      },
    );
  }

  // ==================== 分组栏 ====================
  Widget _buildGroupBar(NoteService service) {
    final groups = service.groups;
    return SizedBox(
      height: 38,
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _buildGroupChip(label: '全部', count: service.totalCount, selected: service.selectedGroupId == null, onTap: () => service.selectGroup(null)),
                const SizedBox(width: 6),
                _buildGroupChip(label: '未分类', count: service.uncategorizedCount, selected: service.selectedGroupId == -1, onTap: () => service.selectGroup(-1)),
                ...groups.map((g) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _buildGroupChip(
                    label: g.name,
                    count: service.notes.where((n) => n.groupId == g.id).length,
                    selected: service.selectedGroupId == g.id,
                    onTap: () => service.selectGroup(g.id),
                    onLongPress: () => _showGroupManageDialog(service, g),
                    onSecondaryTap: () => _showGroupManageDialog(service, g),
                  ),
                )),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // 添加分组
          _buildCircleIconButton(icon: Icons.add, tooltip: '新建分组', onTap: () => _showAddGroupDialog(service)),
          const SizedBox(width: 6),
          // 新建笔记（多巴胺渐变主按钮）
          _buildCircleIconButton(icon: Icons.edit_note, tooltip: '新建笔记', gradient: true, onTap: () => _showAddDialog(service)),
        ],
      ),
    );
  }

  Widget _buildCircleIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool gradient = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: gradient ? const LinearGradient(colors: [Color(0xFF6C8EFF), Color(0xFF4A6CF7)]) : null,
            color: gradient ? null : AppColors.inputBg,
            borderRadius: BorderRadius.circular(19),
          ),
          child: Icon(icon, size: 18, color: gradient ? Colors.white : AppColors.textSecondary),
        ),
      ),
    );
  }

  Widget _buildGroupChip({required String label, required int count, required bool selected, required VoidCallback onTap, VoidCallback? onLongPress, VoidCallback? onSecondaryTap}) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      onSecondaryTap: onSecondaryTap,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? AppTheme.accentBlue : AppColors.inputBg,
          borderRadius: BorderRadius.circular(19),
        ),
        child: Text('$label $count', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: selected ? Colors.white : AppColors.textSecondary)),
      ),
    );
  }

  // ==================== 顶栏（排序+回收站） ====================
  Widget _buildTopBar(NoteService service) {
    return Row(
      children: [
        _buildSortDropdown(service),
        const Spacer(),
        _buildTabChip(label: '全部笔记', count: service.totalCount, active: !_showTrash, onTap: () => setState(() => _showTrash = false)),
        const SizedBox(width: 6),
        _buildTabChip(label: '回收站', count: service.trashed.length, active: _showTrash, onTap: () => setState(() => _showTrash = true)),
      ],
    );
  }

  Widget _buildSortDropdown(NoteService service) {
    return PopupMenuButton<NoteSortMode>(
      initialValue: service.sortMode,
      onSelected: service.setSortMode,
      itemBuilder: (ctx) => [
        const PopupMenuItem(value: NoteSortMode.frequency, child: Text('高频优先', style: TextStyle(fontSize: 12))),
        const PopupMenuItem(value: NoteSortMode.manual, child: Text('手动排序', style: TextStyle(fontSize: 12))),
        const PopupMenuItem(value: NoteSortMode.updated, child: Text('更新时间', style: TextStyle(fontSize: 12))),
        const PopupMenuItem(value: NoteSortMode.created, child: Text('创建时间', style: TextStyle(fontSize: 12))),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: AppColors.inputBg, borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.sort, size: 14, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(_sortModeLabel(service.sortMode), style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ]),
      ),
    );
  }

  String _sortModeLabel(NoteSortMode mode) {
    switch (mode) {
      case NoteSortMode.frequency: return '高频';
      case NoteSortMode.manual: return '手动';
      case NoteSortMode.updated: return '更新';
      case NoteSortMode.created: return '创建';
    }
  }

  Widget _buildTabChip({required String label, required int count, required bool active, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: active ? AppTheme.accentBlue : AppColors.inputBg, borderRadius: BorderRadius.circular(17)),
        child: Text('$label $count', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: active ? Colors.white : AppColors.textSecondary)),
      ),
    );
  }

  // ==================== 批量操作栏 ====================
  Widget _buildBatchBar(NoteService service) {
    final notes = service.notes;
    final allSelected = notes.isNotEmpty && _selectedIds.length == notes.length;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: AppTheme.accentBlue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          Text('已选 ${_selectedIds.length} 条',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF4A6CF7))),
          const SizedBox(width: 8),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _batchActionButton(
                    icon: allSelected ? Icons.deselect : Icons.select_all,
                    label: allSelected ? '取消全选' : '全选',
                    onTap: () => allSelected ? setState(_selectedIds.clear) : _selectAll(notes),
                  ),
                  const SizedBox(width: 6),
                  _batchActionButton(
                    icon: Icons.palette,
                    label: '颜色',
                    onTap: () => _batchPickColor(service),
                  ),
                  const SizedBox(width: 6),
                  _batchActionButton(
                    icon: Icons.drive_file_move,
                    label: '移动',
                    onTap: () => _batchMoveGroup(service),
                  ),
                  const SizedBox(width: 6),
                  _batchActionButton(
                    icon: Icons.delete_outline,
                    label: '删除',
                    danger: true,
                    onTap: () => _batchDelete(service),
                  ),
                  const SizedBox(width: 6),
                  _batchActionButton(
                    icon: Icons.close,
                    label: '退出',
                    onTap: _exitMultiSelect,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _batchActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool danger = false,
  }) {
    final color = danger ? Colors.red : const Color(0xFF4A6CF7);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: danger ? Colors.red.withValues(alpha: 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }

  // ==================== 笔记列表（支持拖动排序） ====================
  Widget _buildNoteList(NoteService service) {
    final notes = service.notes;
    if (notes.isEmpty) {
      return _buildEmptyState(
        icon: Icons.notes,
        title: service.searchKeyword.isNotEmpty ? '没有找到匹配的笔记' : '还没有笔记',
        subtitle: service.searchKeyword.isNotEmpty ? '换个关键词试试' : '在上方输入框快速记录',
      );
    }

    Widget list;
    // 手动排序模式启用 ReorderableListView
    if (service.sortMode == NoteSortMode.manual) {
      list = ReorderableListView.builder(
        padding: const EdgeInsets.all(6),
        itemCount: notes.length,
        onReorder: (oldIndex, newIndex) {
          if (newIndex > oldIndex) newIndex--;
          final ordered = [...notes];
          final item = ordered.removeAt(oldIndex);
          ordered.insert(newIndex, item);
          service.reorder(ordered.map((n) => n.id).toList());
        },
        itemBuilder: (context, index) => Padding(
          key: ValueKey(notes[index].id),
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: _buildNoteCard(notes[index], service, draggable: true),
        ),
      );
    } else {
      list = ListView.separated(
        padding: const EdgeInsets.all(6),
        itemCount: notes.length,
        separatorBuilder: (_, _) => const SizedBox(height: 4),
        itemBuilder: (context, index) => _buildNoteCard(notes[index], service),
      );
    }

    return list;
  }

  Widget _buildNoteCard(NoteCollection note, NoteService service, {bool draggable = false}) {
    final bgColor = _noteColors[note.colorTag.clamp(0, _noteColors.length - 1)];
    final hasContent = note.content.isNotEmpty;
    final selected = _selectedIds.contains(note.id);
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          if (_multiSelectMode) {
            _toggleSelect(note.id);
          } else {
            _showEditDialog(note, service);
          }
        },
        onLongPress: () {
          if (!_multiSelectMode) _enterMultiSelect(note.id);
        },
        hoverColor: Colors.black.withValues(alpha: 0.06),
        splashColor: AppTheme.accentBlue.withValues(alpha: 0.08),
        hoverDuration: const Duration(milliseconds: 150),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 5, 6, 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: _multiSelectMode && selected
                ? Border.all(color: const Color(0xFF4A6CF7), width: 2)
                : null,
          ),
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_multiSelectMode) ...[
              _buildSelectIndicator(selected),
              const SizedBox(width: 8),
            ],
            if (draggable && !_multiSelectMode) ...[
              Icon(Icons.drag_indicator, size: 18, color: AppColors.textHint),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (note.pinned) ...[
                        Icon(Icons.push_pin, size: 13, color: AppColors.textSecondary),
                        const SizedBox(width: 5),
                      ],
                      Expanded(
                        child: Text(note.displayTitle, style: TextStyle(fontSize: 13.5, color: AppColors.textPrimary, height: 1.0, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      if (note.useCount > 0 && !_multiSelectMode)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text('${note.useCount}次', style: TextStyle(fontSize: 9, color: AppColors.textHint)),
                        ),
                      if (!_multiSelectMode) ...[
                        GestureDetector(
                          onTap: () {
                            if (MediaQuery.sizeOf(context).width < 600) {
                              final text = note.content.isNotEmpty
                                  ? note.content
                                  : note.displayTitle;
                              Clipboard.setData(ClipboardData(text: text));
                              service.recordUse(note.id);
                              ToastOverlay.show(context, '已复制');
                            } else {
                              _copyNote(note, service);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppTheme.accentBlue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              MediaQuery.sizeOf(context).width < 600
                                  ? Icons.copy
                                  : Icons.input,
                              size: 14,
                              color: AppTheme.accentBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        _buildPopupMenu(note, service),
                      ],
                    ],
                  ),
                  if (hasContent)
                    Text(note.content, style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.15), maxLines: 2, overflow: TextOverflow.ellipsis),
                  Text(_formatTime(note.updatedAt), style: TextStyle(fontSize: 9.5, color: AppColors.textHint, height: 1.0)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }

  Widget _buildSelectIndicator(bool selected) {
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? const Color(0xFF4A6CF7) : Colors.transparent,
        shape: BoxShape.circle,
        border: selected ? null : Border.all(color: AppColors.textHint, width: 1.5),
      ),
      child: selected ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
    );
  }

  Widget _buildPopupMenu(NoteCollection note, NoteService service) {
    return PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      splashRadius: 0,
      tooltip: '',
      child: const _MoreIcon(),
      onSelected: (value) {
        switch (value) {
          case 'batch': _enterMultiSelect(note.id); break;
          case 'copy': _copyNote(note, service); break;
          case 'pin': service.togglePin(note.id); break;
          case 'edit': _showEditDialog(note, service); break;
          case 'color': _showColorPicker(note, service); break;
          case 'group': _showMoveGroupDialog(note, service); break;
          case 'delete': service.softDelete(note.id); break;
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'batch',
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [Icon(Icons.checklist, size: 16), const SizedBox(width: 8), Text('批量编辑', style: TextStyle(fontSize: 13))]),
        ),
        PopupMenuItem(
          value: 'copy',
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [Icon(Icons.copy, size: 16), const SizedBox(width: 8), Text('复制', style: TextStyle(fontSize: 13))]),
        ),
        PopupMenuItem(
          value: 'pin',
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [Icon(note.pinned ? Icons.push_pin : Icons.push_pin_outlined, size: 16), const SizedBox(width: 8), Text(note.pinned ? '取消置顶' : '置顶', style: TextStyle(fontSize: 13))]),
        ),
        PopupMenuItem(
          value: 'edit',
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [Icon(Icons.edit, size: 16), const SizedBox(width: 8), Text('编辑', style: TextStyle(fontSize: 13))]),
        ),
        PopupMenuItem(
          value: 'color',
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [Icon(Icons.palette, size: 16), const SizedBox(width: 8), Text('颜色', style: TextStyle(fontSize: 13))]),
        ),
        PopupMenuItem(
          value: 'group',
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [Icon(Icons.drive_file_move, size: 16), const SizedBox(width: 8), Text('移动分组', style: TextStyle(fontSize: 13))]),
        ),
        PopupMenuItem(
          value: 'delete',
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [Icon(Icons.delete_outline, size: 16, color: Colors.red), const SizedBox(width: 8), Text('删除', style: TextStyle(fontSize: 13, color: Colors.red))]),
        ),
      ],
    );
  }

  // ==================== 回收站 ====================
  Widget _buildTrashList(NoteService service) {
    final trashed = service.trashed;
    if (trashed.isEmpty) return _buildEmptyState(icon: Icons.delete_outline, title: '回收站为空', subtitle: '删除的笔记会在这里保留');
    return Column(
      children: [
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.only(bottom: 8),
            itemCount: trashed.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final note = trashed[index];
              return Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                decoration: BoxDecoration(color: AppColors.inputBg, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    Expanded(child: Text(note.displayTitle, style: TextStyle(fontSize: 13, color: AppColors.textHint, decoration: TextDecoration.lineThrough), maxLines: 2, overflow: TextOverflow.ellipsis)),
                    GestureDetector(onTap: () => service.restore(note.id), child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.restore, size: 18, color: AppTheme.accentBlue))),
                    GestureDetector(onTap: () => service.permanentDelete(note.id), child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.delete_forever, size: 18, color: Colors.red))),
                  ],
                ),
              );
            },
          ),
        ),
        if (trashed.isNotEmpty)
          GestureDetector(
            onTap: service.clearTrash,
            child: Container(
              width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.delete_sweep, size: 16, color: Colors.red),
                const SizedBox(width: 6),
                Text('清空回收站', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.red)),
              ]),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState({required IconData icon, required String title, required String subtitle}) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 40, color: AppColors.textHint),
        const SizedBox(height: 10),
        Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
        const SizedBox(height: 4),
        Text(subtitle, style: TextStyle(fontSize: 12, color: AppColors.textHint)),
      ]),
    );
  }

  // ==================== 操作方法 ====================

  /// 点击笔记：记录使用 + 按设置执行复制/上屏
  void _copyNote(NoteCollection note, NoteService service) {
    final text = note.content.isNotEmpty ? note.content : note.displayTitle;
    service.recordUse(note.id);
    switch (AppSettingsService.instance.noteBehavior) {
      case NoteClickBehavior.copy:
        Clipboard.setData(ClipboardData(text: text));
        ToastOverlay.show(context, '已复制');
        break;
      case NoteClickBehavior.pasteAndCopy:
        BackgroundPasteService.instance.copyAndPaste(text);
        break;
    }
  }

  // ==================== 批量操作 ====================

  Future<void> _batchDelete(NoteService service) async {
    final ids = _selectedIds.toList();
    await service.batchSoftDelete(ids);
    ToastOverlay.show(context, '已删除 ${ids.length} 条');
    _exitMultiSelect();
  }

  void _batchMoveGroup(NoteService service) {
    final groups = service.groups;
    showModalBottomSheet(
      context: context, backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.cardBg, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('移动 ${_selectedIds.length} 条到分组', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 12),
          _buildGroupOption(label: '未分类', selected: false, onTap: () async {
            await service.batchMoveToGroup(_selectedIds.toList(), null);
            if (ctx.mounted) Navigator.of(ctx).pop();
            _exitMultiSelect();
          }),
          ...groups.map((g) => _buildGroupOption(label: g.name, selected: false, onTap: () async {
            await service.batchMoveToGroup(_selectedIds.toList(), g.id);
            if (ctx.mounted) Navigator.of(ctx).pop();
            _exitMultiSelect();
          })),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  void _batchPickColor(NoteService service) {
    showModalBottomSheet(
      context: context, backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.cardBg, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('为 ${_selectedIds.length} 条选色', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: List.generate(_noteColors.length, (i) {
            return GestureDetector(
              onTap: () async {
                await service.batchSetColor(_selectedIds.toList(), i);
                if (ctx.mounted) Navigator.of(ctx).pop();
                _exitMultiSelect();
              },
              child: Container(width: 40, height: 40, decoration: BoxDecoration(color: _noteColors[i], shape: BoxShape.circle)),
            );
          })),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }

  /// 防止双击圆形按钮短时间内连开两个新建对话框
  bool _openingAddDialog = false;

  void _showAddDialog(NoteService service) {
    if (_openingAddDialog) return;
    _openingAddDialog = true;
    // 在某个分组视图下新建时，新笔记默认归属该分组；
    // "全部"(null) 与 "未分类"(-1) 均视为不指定分组。
    final gid = service.selectedGroupId;
    final initialGroupId = (gid != null && gid >= 0) ? gid : null;
    showDialog(
      context: context,
      builder: (_) => NoteEditorPage(initialGroupId: initialGroupId),
    ).then((_) => _openingAddDialog = false);
  }

  void _showEditDialog(NoteCollection note, NoteService service) {
    showDialog(
      context: context,
      builder: (_) => NoteEditorPage(note: note),
    );
  }

  InputDecoration _inputDecoration(String hint) => InputDecoration(
    hintText: hint, hintStyle: TextStyle(color: AppColors.textHint),
    filled: true, fillColor: AppColors.inputBg,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
  );

  void _showColorPicker(NoteCollection note, NoteService service) {
    showModalBottomSheet(
      context: context, backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.cardBg, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('选择颜色', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: List.generate(_noteColors.length, (i) {
            final selected = note.colorTag == i;
            return GestureDetector(
              onTap: () { service.setColor(note.id, i); Navigator.of(ctx).pop(); },
              child: Container(width: 40, height: 40, decoration: BoxDecoration(color: _noteColors[i], shape: BoxShape.circle, border: selected ? Border.all(color: _noteDotColors[i], width: 3) : null)),
            );
          })),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }

  void _showMoveGroupDialog(NoteCollection note, NoteService service) {
    final groups = service.groups;
    showModalBottomSheet(
      context: context, backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.cardBg, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('移动到分组', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 12),
          _buildGroupOption(label: '未分类', selected: note.groupId == null, onTap: () { service.moveToGroup(note.id, null); Navigator.of(ctx).pop(); }),
          ...groups.map((g) => _buildGroupOption(label: g.name, selected: note.groupId == g.id, onTap: () { service.moveToGroup(note.id, g.id); Navigator.of(ctx).pop(); })),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Widget _buildGroupOption({required String label, required bool selected, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(color: selected ? AppTheme.accentBlue.withValues(alpha: 0.1) : AppColors.inputBg, borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          if (selected) Icon(Icons.check, size: 16, color: AppTheme.accentBlue),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(fontSize: 13, color: selected ? AppTheme.accentBlue : AppColors.textPrimary, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  void _showAddGroupDialog(NoteService service) {
    final controller = TextEditingController();
    showDialog(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.cardBg,
      title: Text('新建分组', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      content: TextField(controller: controller, autofocus: true, decoration: _inputDecoration('分组名称')),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('取消', style: TextStyle(color: AppColors.textSecondary))),
        TextButton(onPressed: () { final name = controller.text.trim(); if (name.isNotEmpty) service.addGroup(name); Navigator.of(ctx).pop(); }, child: const Text('创建', style: TextStyle(color: AppTheme.accentBlue, fontWeight: FontWeight.w600))),
      ],
    ));
  }

  void _showGroupManageDialog(NoteService service, NoteGroup group) {
    showModalBottomSheet(
      context: context, backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.cardBg, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: Icon(Icons.edit, size: 20), title: Text('重命名', style: TextStyle(fontSize: 14)), onTap: () { Navigator.of(ctx).pop(); _showRenameGroupDialog(service, group); }),
          ListTile(leading: Icon(Icons.delete_outline, size: 20, color: Colors.red), title: Text('删除分组', style: TextStyle(fontSize: 14, color: Colors.red)), onTap: () { service.deleteGroup(group.id); Navigator.of(ctx).pop(); }),
        ]),
      ),
    );
  }

  void _showRenameGroupDialog(NoteService service, NoteGroup group) {
    final controller = TextEditingController(text: group.name);
    showDialog(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.cardBg,
      title: Text('重命名分组', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      content: TextField(controller: controller, autofocus: true, decoration: _inputDecoration('分组名称')),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('取消', style: TextStyle(color: AppColors.textSecondary))),
        TextButton(onPressed: () { final name = controller.text.trim(); if (name.isNotEmpty) service.updateGroup(group.id, name: name); Navigator.of(ctx).pop(); }, child: const Text('保存', style: TextStyle(color: AppTheme.accentBlue, fontWeight: FontWeight.w600))),
      ],
    ));
  }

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

/// 三点菜单纯图标按钮：默认透明无背景，hover 时显示浅灰圆角背景
class _MoreIcon extends StatefulWidget {
  const _MoreIcon();

  @override
  State<_MoreIcon> createState() => _MoreIconState();
}

class _MoreIconState extends State<_MoreIcon> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: _hover ? Colors.black.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          Icons.more_horiz,
          size: 14,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
