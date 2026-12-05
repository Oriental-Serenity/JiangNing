import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lunar/lunar.dart';

import '../theme/app_theme.dart';
import '../theme/app_colors.dart';
import '../services/theme_service.dart';
import '../models/task_collection.dart';
import '../models/task_group.dart';
import '../services/task_service.dart';
import '../services/auth_service.dart';
import '../services/cloud_sync_service.dart';
import 'task_edit_dialog.dart';
import 'task_batch_toolbar.dart';

/// 任务清单区域 - 智能视图 + 分组 + 日期/重复
class TaskSection extends StatefulWidget {
  const TaskSection({super.key});

  @override
  State<TaskSection> createState() => _TaskSectionState();
}

class _TaskSectionState extends State<TaskSection> {
  TaskCollection? _lastDeleted;
  Timer? _undoTimer;
  bool _batchMode = false;
  final Set<int> _selectedIds = {};
  // 智能视图
  static const _views = [
    {'key': 'all', 'label': '全部'},
    {'key': 'today', 'label': '今日'},
    {'key': 'upcoming3', 'label': '3天'},
    {'key': 'upcoming7', 'label': '7天'},
    {'key': 'completed', 'label': '已完成'},
  ];

  List<TaskGroup> get _groups => TaskService.instance.groups;
  String get _view => TaskService.instance.view;
  int? get _selectedGroupId => TaskService.instance.selectedGroupId;
  List<TaskCollection> get _visibleTasks => TaskService.instance.visibleTasks;

  late final Listenable _listenable;

  @override
  void initState() {
    super.initState();
    _listenable = Listenable.merge([ThemeService.instance, TaskService.instance]);
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _listenable,
      builder: (context, _) {
        return PopScope(
          canPop: !_batchMode,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_batchMode) _exitBatchMode();
          },
          child: Container(
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            boxShadow: AppTheme.cardShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _batchMode ? _buildBatchToolbar() : _buildHeader(),
                  const SizedBox(height: 10),
                  const SizedBox(height: 4),
                  if (!_batchMode) _buildGroupChips(),
                  const SizedBox(height: 10),
                  Expanded(child: _buildList()),
                  if (_lastDeleted != null) _buildUndoBar(),
                ],
              ),
            ),
          ),
        ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _views.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final v = _views[i];
                final selected = _view == v['key'];
                return Material(
                  color: selected ? AppTheme.accentBlue : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => TaskService.instance.setView(v['key']!),
                    hoverColor: selected
                        ? Colors.white.withValues(alpha: 0.15)
                        : AppColors.inputBg,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: AppTheme.accentBlue.withValues(
                                    alpha: 0.32,
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        v['label']!,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: selected
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(width: 10),
        _HeaderIconButton(
          icon: Icons.add,
          primary: true,
          onTap: () => _openEditDialog(),
        ),
        const SizedBox(width: 8),
        _HeaderIconButton(icon: Icons.more_horiz, onTap: _showMoreMenu),
      ],
    );
  }

  Widget _buildBatchToolbar() {
    final visibleIds = _visibleTasks.map((task) => task.id).toSet();
    final allSelected =
        visibleIds.isNotEmpty && visibleIds.every(_selectedIds.contains);
    final hasSelection = _selectedIds.isNotEmpty;
    return TaskBatchToolbar(
      selectedCount: _selectedIds.length,
      allSelected: allSelected,
      onToggleAll: () {
        setState(() {
          if (allSelected) {
            _selectedIds.removeAll(visibleIds);
          } else {
            _selectedIds.addAll(visibleIds);
          }
        });
      },
      onComplete: hasSelection ? _batchToggleCompleted : null,
      onMove: hasSelection ? _showBatchMoveMenu : null,
      onDelete: hasSelection ? _confirmBatchDelete : null,
      onClose: _exitBatchMode,
    );
  }

  // 分组 chip
  Widget _buildGroupChips() {
    return SizedBox(
      height: 26,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          // 全部分组
          Material(
            color: _selectedGroupId == null
                ? AppTheme.accentBlue.withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => TaskService.instance.selectGroup(null),
              hoverColor: Colors.black.withValues(alpha: 0.04),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                child: Text(
                  '全部分组',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: _selectedGroupId == null
                        ? AppTheme.accentBlue
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
          ..._groups.map((g) {
            final selected = _selectedGroupId == g.id;
            return Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Material(
                color: selected
                    ? AppTheme.accentBlue.withValues(alpha: 0.15)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => TaskService.instance.selectGroup(g.id),
                  onLongPress: () => _showGroupMenu(g),
                  onSecondaryTap: () => _showGroupMenu(g),
                  hoverColor: Colors.black.withValues(alpha: 0.04),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    child: Text(
                      g.name,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? AppTheme.accentBlue
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
          // 新建分组
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Material(
              color: AppColors.inputBg,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _showAddGroupDialog,
                hoverColor: Colors.black.withValues(alpha: 0.06),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.add,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    final list = _visibleTasks;

    if (list.isEmpty) {
      return Center(
        child: Text(
          _view == 'completed' ? '暂无已完成任务' : '暂无待办，点击 + 添加',
          style: TextStyle(fontSize: 13, color: AppColors.textHint),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      child: Column(children: list.map((t) => _buildTaskTile(t)).toList()),
    );
  }

  Widget _buildTaskTile(TaskCollection item) {
    final dueLabel = _formatDue(item);
    final selected = _selectedIds.contains(item.id);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: _TaskTile(
        item: item,
        dueLabel: dueLabel,
        selected: selected,
        batchMode: _batchMode,
        onTap: () {
          if (!_batchMode) {
            _openEditDialog(task: item);
            return;
          }
          setState(() {
            if (selected) {
              _selectedIds.remove(item.id);
            } else {
              _selectedIds.add(item.id);
            }
          });
        },
        onCheckboxTap: _batchMode
            ? null
            : () => TaskService.instance.toggle(item.id),
        onLongPress: _batchMode
            ? null
            : () => setState(() {
                _batchMode = true;
                _selectedIds.add(item.id);
              }),
        onDelete: () => _deleteTask(item),
        dueChipColor: _dueChipColor(item),
      ),
    );
  }

  /// 到期标签配色：已完成绿 / 逾期红 / 其余蓝
  Color _dueChipColor(TaskCollection item) {
    if (item.completed) return AppTheme.accentGreen;
    if (_isOverdue(item)) return const Color(0xFFEF5350);
    return AppTheme.accentBlue;
  }

  void _exitBatchMode() {
    setState(() {
      _batchMode = false;
      _selectedIds.clear();
    });
  }

  Future<void> _batchToggleCompleted() async {
    final selected = _visibleTasks
        .where((task) => _selectedIds.contains(task.id))
        .toList(growable: false);
    if (selected.isEmpty) return;
    final markCompleted = selected.any((task) => !task.completed);
    for (final task in selected) {
      if (task.completed != markCompleted) {
        await TaskService.instance.toggle(task.id);
      }
    }
    if (mounted) _exitBatchMode();
  }

  Future<void> _showBatchMoveMenu() async {
    final groupId = await showModalBottomSheet<int?>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Material(
        color: AppColors.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                child: Row(
                  children: [
                    Text(
                      '移动到分组',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: Icon(
                  Icons.inbox_outlined,
                  color: AppColors.textSecondary,
                ),
                title: Text(
                  '未分组',
                  style: TextStyle(color: AppColors.textPrimary),
                ),
                onTap: () => Navigator.of(sheetContext).pop(-1),
              ),
              ..._groups.map(
                (group) => ListTile(
                  leading: const Icon(
                    Icons.folder_rounded,
                    color: AppTheme.accentBlue,
                  ),
                  title: Text(
                    group.name,
                    style: TextStyle(color: AppColors.textPrimary),
                  ),
                  onTap: () => Navigator.of(sheetContext).pop(group.id),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (groupId == null || !mounted) return;
    await TaskService.instance.batchMoveToGroup(
      _selectedIds,
      groupId == -1 ? null : groupId,
    );
    if (mounted) _exitBatchMode();
  }

  Future<void> _confirmBatchDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: Text(
          '删除所选任务？',
          style: TextStyle(color: AppColors.textPrimary, fontSize: 16),
        ),
        content: Text(
          '将删除 ${_selectedIds.length} 项任务，此操作不可撤销。',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('取消', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除', style: TextStyle(color: Color(0xFFFF5C75))),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await TaskService.instance.batchDelete(_selectedIds);
    if (mounted) _exitBatchMode();
  }

  void _openEditDialog({TaskCollection? task}) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => TaskEditDialog(task: task),
    );
    if (result == null) return;

    final title = result['title'] as String;
    final note = result['note'] as String?;
    final dueDate = result['dueDate'] as DateTime?;
    final repeatType = result['repeatType'] as int;
    final repeatInterval = result['repeatInterval'] as int?;
    final groupId = result['groupId'] as int?;
    final isLunar = result['isLunar'] as bool? ?? false;
    final completed = result['completed'] as bool?;

    final multiDatesJson = result['multiDatesJson'] as String?;

    if (task == null) {
      await TaskService.instance.add(
        title,
        note: note,
        dueDate: dueDate,
        repeatType: repeatType,
        repeatInterval: repeatInterval,
        groupId: groupId,
        isLunar: isLunar,
        dueDatesJson: multiDatesJson,
      );
    } else {
      await TaskService.instance.updateTask(
        task.id,
        title: title,
        note: note,
        dueDate: dueDate,
        repeatType: repeatType,
        repeatInterval: repeatInterval,
        groupId: groupId,
        isLunar: isLunar,
        dueDatesJson: multiDatesJson,
        completed: completed,
      );
    }
  }

  Future<void> _showAddGroupDialog() async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: Text(
          '新建分组',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        content: SingleChildScrollView(
          child: TextField(
            controller: ctrl,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) {
              final name = ctrl.text.trim();
              if (name.isNotEmpty) {
                TaskService.instance.addGroup(name);
              }
              Navigator.of(ctx).pop();
            },
            style: TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: '分组名称',
              hintStyle: TextStyle(color: AppColors.textHint),
              filled: true,
              fillColor: AppColors.inputBg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('取消', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isNotEmpty) {
                TaskService.instance.addGroup(name);
              }
              Navigator.of(ctx).pop();
            },
            child: const Text(
              '创建',
              style: TextStyle(
                color: AppTheme.accentBlue,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  void _showGroupMenu(TaskGroup g) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: AppColors.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit, color: AppTheme.accentBlue),
                title: Text(
                  '重命名「${g.name}」',
                  style: TextStyle(color: AppColors.textPrimary),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showRenameGroupDialog(g);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: Text(
                  '删除分组',
                  style: TextStyle(color: AppColors.textPrimary),
                ),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await TaskService.instance.deleteGroup(g.id);
                },
              ),
              ListTile(
                leading: Icon(Icons.close, color: AppColors.textSecondary),
                title: Text(
                  '取消',
                  style: TextStyle(color: AppColors.textPrimary),
                ),
                onTap: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showRenameGroupDialog(TaskGroup g) async {
    final ctrl = TextEditingController(text: g.name);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: Text(
          '重命名分组',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        content: SingleChildScrollView(
          child: TextField(
            controller: ctrl,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) {
              final name = ctrl.text.trim();
              if (name.isNotEmpty) {
                TaskService.instance.renameGroup(g.id, name);
              }
              Navigator.of(ctx).pop();
            },
            style: TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: '分组名称',
              hintStyle: TextStyle(color: AppColors.textHint),
              filled: true,
              fillColor: AppColors.inputBg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('取消', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isNotEmpty) TaskService.instance.renameGroup(g.id, name);
              Navigator.of(ctx).pop();
            },
            child: const Text(
              '保存',
              style: TextStyle(
                color: AppTheme.accentBlue,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  Widget _buildUndoBar() => Container(
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(color: const Color(0xFF323232), borderRadius: BorderRadius.circular(10)),
    child: Row(children: [
      Expanded(child: Text('已删除「${_lastDeleted!.title}」', style: const TextStyle(color: Colors.white, fontSize: 12))),
      TextButton(
        onPressed: () async {
          final task = _lastDeleted;
          if (task == null) return;
          _undoTimer?.cancel();
          await TaskService.instance.insert(task);
          if (mounted) setState(() => _lastDeleted = null);
        },
        child: const Text('撤销', style: TextStyle(color: Color(0xFF8AB4FF))),
      ),
    ]),
  );

  void _deleteTask(TaskCollection item) async {
    await TaskService.instance.delete(item.id);
    _undoTimer?.cancel();
    setState(() => _lastDeleted = item);
    _undoTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _lastDeleted = null);
    });
  }

  Future<void> _showMoreMenu() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ListenableBuilder(
        listenable: TaskService.instance,
        builder: (context, _) => Material(
          color: AppColors.cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: Icon(
                    Icons.task_alt_rounded,
                    color: TaskService.instance.showCompleted
                        ? AppTheme.accentGreen
                        : AppColors.textSecondary,
                  ),
                  title: Text(
                    '显示已完成',
                    style: TextStyle(color: AppColors.textPrimary),
                  ),
                  trailing: Switch(
                    value: TaskService.instance.showCompleted,
                    activeThumbColor: AppTheme.accentGreen,
                    onChanged: TaskService.instance.setShowCompleted,
                  ),
                  onTap: () => TaskService.instance.setShowCompleted(
                    !TaskService.instance.showCompleted,
                  ),
                ),
                ListTile(
                  leading: Icon(
                    Icons.warning_amber_rounded,
                    color: TaskService.instance.showOverdue
                        ? AppTheme.accentOrange
                        : AppColors.textSecondary,
                  ),
                  title: Text(
                    '显示逾期',
                    style: TextStyle(color: AppTheme.textPrimary),
                  ),
                  trailing: Switch(
                    value: TaskService.instance.showOverdue,
                    activeThumbColor: AppTheme.accentOrange,
                    onChanged: TaskService.instance.setShowOverdue,
                  ),
                  onTap: () => TaskService.instance.setShowOverdue(
                    !TaskService.instance.showOverdue,
                  ),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.checklist,
                    color: AppTheme.accentBlue,
                  ),
                  title: Text(
                    '批量编辑',
                    style: TextStyle(color: AppColors.textPrimary),
                  ),
                  onTap: () => Navigator.of(ctx).pop('batch'),
                ),
                ListTile(
                  leading: const Icon(Icons.delete_sweep, color: Colors.red),
                  title: Text(
                    '清除已完成',
                    style: TextStyle(color: AppColors.textPrimary),
                  ),
                  onTap: () => Navigator.of(ctx).pop('clearCompleted'),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.sync_rounded,
                    color: AppTheme.accentBlue,
                  ),
                  title: Text(
                    '立即同步',
                    style: TextStyle(color: AppColors.textPrimary),
                  ),
                  onTap: () => Navigator.of(ctx).pop('sync'),
                ),
                ListTile(
                  leading: Icon(Icons.close, color: AppColors.textSecondary),
                  title: Text(
                    '取消',
                    style: TextStyle(color: AppColors.textPrimary),
                  ),
                  onTap: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'sync':
        await _syncNow();
        break;
      case 'batch':
        setState(() {
          _batchMode = true;
          _selectedIds.clear();
        });
        break;
      case 'clearCompleted':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: AppColors.cardBg,
            title: Text(
              '清除已完成任务？',
              style: TextStyle(color: AppColors.textPrimary, fontSize: 16),
            ),
            content: Text(
              '已完成任务将被永久删除。',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(
                  '取消',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text(
                  '清除',
                  style: TextStyle(color: Color(0xFFFF5C75)),
                ),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await TaskService.instance.clearCompleted();
        }
        break;
    }
  }

  Future<void> _syncNow() async {
    if (!AuthService.instance.isLoggedIn) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('请先登录后再同步')));
      }
      return;
    }
    await CloudSyncService.instance.syncNow();
    if (!mounted) return;
    final error = CloudSyncService.instance.lastError;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error == null ? CloudSyncService.instance.lastSyncSummary : '同步失败，请检查网络')),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  bool _isOverdue(TaskCollection item) {
    if (item.completed || item.dueDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return item.dueDate!.isBefore(today);
  }

  String? _formatDue(TaskCollection item) {
    if (item.dueDate == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(
      item.dueDate!.year,
      item.dueDate!.month,
      item.dueDate!.day,
    );
    final diff = due.difference(today).inDays;

    // 农历显示
    if (item.isLunar) {
      final d = item.dueDate!;
      final solar = Solar.fromYmd(d.year, d.month, d.day);
      final lunar = Lunar.fromSolar(solar);
      final day = lunar.getDayInChinese();
      // 优先显示节日名（中秋、春节、端午等），否则显示农历日（初八、十五）
      final festivals = lunar.getFestivals();
      final label = festivals.isNotEmpty ? festivals.first : '农历$day';
      if (diff == 0) return '今天($label)';
      if (diff == 1) return '明天($label)';
      if (diff == -1) return '昨天($label)';
      if (diff < 0) return '$label 逾期';
      return label;
    }

    if (diff == 0) return '今天';
    if (diff == 1) return '明天';
    if (diff == 2) return '后天';
    if (diff == -1) return '昨天';
    if (diff < 0) return '逾期${-diff}天';
    return '${due.month}月${due.day}日';
  }
}

class _HeaderIconButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final bool primary;

  const _HeaderIconButton({
    required this.icon,
    this.onTap,
    this.primary = false,
  });

  @override
  State<_HeaderIconButton> createState() => _HeaderIconButtonState();
}

class _HeaderIconButtonState extends State<_HeaderIconButton> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.primary
        ? (_hovering
              ? AppTheme.accentBlue.withValues(alpha: 0.85)
              : AppTheme.accentBlue)
        : (_hovering ? AppColors.selectedBg : AppColors.inputBg);
    final fg = widget.primary ? Colors.white : AppColors.textSecondary;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(widget.primary ? 16 : 10),
            boxShadow: widget.primary
                ? [
                    BoxShadow(
                      color: AppTheme.accentBlue.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Icon(widget.icon, size: 18, color: fg),
        ),
      ),
    );
  }
}

/// 单个任务行 - 独立 hover 状态，Material+InkWell 自然交互
class _TaskTile extends StatefulWidget {
  final TaskCollection item;
  final String? dueLabel;
  final bool selected;
  final bool batchMode;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onCheckboxTap;
  final VoidCallback onDelete;
  final Color dueChipColor;

  const _TaskTile({
    required this.item,
    required this.dueLabel,
    required this.selected,
    required this.batchMode,
    required this.onTap,
    required this.onLongPress,
    required this.onCheckboxTap,
    required this.onDelete,
    required this.dueChipColor,
  });

  @override
  State<_TaskTile> createState() => _TaskTileState();
}

class _TaskTileState extends State<_TaskTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final hasNote = item.note != null && item.note!.isNotEmpty;
    final hasRepeat = item.repeatType != 0;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        hoverColor: AppColors.inputBg,
        splashColor: AppTheme.accentBlue.withValues(alpha: 0.06),
        hoverDuration: const Duration(milliseconds: 150),
        onHover: (h) => setState(() => _hovered = h),
        child: Container(
          decoration: widget.selected
              ? BoxDecoration(
                  color: AppTheme.accentBlue.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                )
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Row(
            crossAxisAlignment: hasNote
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              // 勾选框
              GestureDetector(
                onTap: widget.onCheckboxTap ?? widget.onTap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: widget.batchMode
                        ? (widget.selected ? AppTheme.accentBlue : Colors.white)
                        : (item.completed
                              ? AppTheme.accentGreen
                              : Colors.white),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: widget.batchMode
                          ? (widget.selected
                                ? Colors.transparent
                                : AppColors.textHint.withValues(alpha: 0.45))
                          : (item.completed
                                ? Colors.transparent
                                : AppColors.textHint.withValues(alpha: 0.45)),
                      width: 1.6,
                    ),
                    boxShadow:
                        (widget.batchMode ? widget.selected : item.completed)
                        ? [
                            BoxShadow(
                              color:
                                  (widget.batchMode
                                          ? AppTheme.accentBlue
                                          : AppTheme.accentGreen)
                                      .withValues(alpha: 0.35),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: (widget.batchMode ? widget.selected : item.completed)
                      ? const Icon(Icons.check, size: 15, color: Colors.white)
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: item.completed
                            ? FontWeight.w400
                            : FontWeight.w500,
                        color: item.completed
                            ? AppColors.textHint
                            : AppColors.textPrimary,
                        decoration: item.completed
                            ? TextDecoration.lineThrough
                            : null,
                        decorationColor: AppColors.textHint,
                      ),
                    ),
                    if (hasNote) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.note!,
                        style: TextStyle(
                          fontSize: 11,
                          color: item.completed
                              ? AppColors.textHint
                              : AppColors.textSecondary,
                          height: 1.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (widget.dueLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: widget.dueChipColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    widget.dueLabel!,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: widget.dueChipColor,
                    ),
                  ),
                ),
              if (hasRepeat) ...[
                const SizedBox(width: 5),
                Icon(Icons.repeat, size: 13, color: AppColors.textHint),
              ],
              if (!widget.batchMode)
                GestureDetector(
                  onTap: widget.onDelete,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    margin: const EdgeInsets.only(left: 6),
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _hovered
                          ? Colors.red.withValues(alpha: 0.08)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.close,
                      size: 16,
                      color: _hovered ? Colors.red : AppColors.textHint,
                    ),
                  ),
                ),
            ],
          ),
          ),
        ),
      ),
    );
  }
}
