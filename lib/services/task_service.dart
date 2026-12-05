import 'package:flutter/foundation.dart';

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/task_collection.dart';
import '../models/task_group.dart';
import '../models/sync_tombstone.dart';
import 'backup_entity_codec.dart';
import 'json_repo.dart';
import 'sync_metadata.dart';
import 'task_recurrence.dart';
import 'task_widget_service.dart';

export 'task_recurrence.dart' show RepeatType;

/// 待办任务服务 - JSON 本地存储，支持分组/截止日期/重复
class TaskService extends ChangeNotifier {
  TaskService._internal();
  static final TaskService instance = TaskService._internal();

  JsonRepo get _repo => JsonRepo.instance;

  TaskCollection? taskById(int id) {
    for (final t in _repo.tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  TaskGroup? groupById(int id) {
    for (final g in _repo.taskGroups) {
      if (g.id == id) return g;
    }
    return null;
  }

  /// 数据被外部导入或清除后刷新，并移除已经失效的分组筛选。
  Future<void> refresh() async {
    if (_selectedGroupId != null && groupById(_selectedGroupId!) == null) {
      _selectedGroupId = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('task_group_id');
    }
    notifyListeners();
  }

  bool _initialized = false;
  static const _validViews = {
    'all',
    'today',
    'upcoming3',
    'upcoming7',
    'completed',
  };
  static const _validSorts = {'dueDate', 'createdAt', 'manual'};

  /// 与桌面端共用、并写入云端快照的待办显示设置。
  static const taskViewKey = 'task_view';
  static const taskSortKey = 'task_sort_by';
  static const taskShowCompletedKey = 'task_show_completed';
  static const taskShowOverdueKey = 'task_show_overdue';
  static const taskSyncSettingKeys = <String>{
    taskViewKey,
    taskSortKey,
    taskShowCompletedKey,
    taskShowOverdueKey,
  };

  /// 当前选中分组（null = 全部）
  int? _selectedGroupId;
  int? get selectedGroupId => _selectedGroupId;

  /// 当前智能视图：all / today / upcoming3 / upcoming7 / completed
  String _view = 'all';
  String get view => _view;

  /// 排序方式：dueDate / createdAt / manual
  String _sortBy = 'dueDate';
  String get sortBy => _sortBy;

  bool _showCompleted = false;
  bool get showCompleted => _showCompleted;
  bool _showOverdue = true;
  bool get showOverdue => _showOverdue;

  /// 当前待办设置快照，桌面端和 Android 端使用同一组字段。
  Map<String, dynamic> get syncSettings => {
    taskViewKey: _view,
    taskSortKey: _sortBy,
    taskShowCompletedKey: _showCompleted,
    taskShowOverdueKey: _showOverdue,
  };

  void setSortBy(String s) {
    if (!_validSorts.contains(s) || _sortBy == s) return;
    _sortBy = s;
    SharedPreferences.getInstance().then((p) => p.setString(taskSortKey, s));
    notifyListeners();
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    final prefs = await SharedPreferences.getInstance();
    final savedView = prefs.getString(taskViewKey);
    final savedSort = prefs.getString(taskSortKey);
    _view = _validViews.contains(savedView) ? savedView! : 'all';
    _sortBy = _validSorts.contains(savedSort) ? savedSort! : 'dueDate';
    _showCompleted = prefs.getBool(taskShowCompletedKey) ?? false;
    _showOverdue = prefs.getBool(taskShowOverdueKey) ?? true;
    _selectedGroupId = prefs.getInt('task_group_id');
    if (_selectedGroupId != null && groupById(_selectedGroupId!) == null) {
      _selectedGroupId = null;
      await prefs.remove('task_group_id');
    }
  }

  Future<void> reloadSettings() async {
    _initialized = false;
    _view = 'all';
    _sortBy = 'dueDate';
    _showCompleted = false;
    _showOverdue = true;
    _selectedGroupId = null;
    await init();
    notifyListeners();
  }

  void setView(String view) {
    if (!_validViews.contains(view) || _view == view) return;
    _view = view;
    SharedPreferences.getInstance().then((p) async {
      await p.setString(taskViewKey, view);
      await TaskWidgetService.setFilter(view, _selectedGroupId);
      await TaskWidgetService.refresh();
    });
    notifyListeners();
  }

  Future<void> setShowCompleted(bool value) async {
    if (_showCompleted == value) return;
    _showCompleted = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(taskShowCompletedKey, value);
    await TaskWidgetService.refresh();
  }

  Future<void> setShowOverdue(bool value) async {
    if (_showOverdue == value) return;
    _showOverdue = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(taskShowOverdueKey, value);
    await TaskWidgetService.refresh();
  }

  /// 应用云端同步来的待办显示设置，不触发再次同步，避免同步回环。
  Future<void> applySyncedSettings(Map<String, dynamic> settings) async {
    final nextView = settings[taskViewKey];
    final nextSort = settings[taskSortKey];
    final nextShowCompleted = settings[taskShowCompletedKey];
    final nextShowOverdue = settings[taskShowOverdueKey];
    final prefs = await SharedPreferences.getInstance();
    var changed = false;

    if (nextView is String && _validViews.contains(nextView)) {
      if (_view != nextView) changed = true;
      _view = nextView;
      await prefs.setString(taskViewKey, nextView);
    }
    if (nextSort is String && _validSorts.contains(nextSort)) {
      if (_sortBy != nextSort) changed = true;
      _sortBy = nextSort;
      await prefs.setString(taskSortKey, nextSort);
    }
    if (nextShowCompleted is bool) {
      if (_showCompleted != nextShowCompleted) changed = true;
      _showCompleted = nextShowCompleted;
      await prefs.setBool(taskShowCompletedKey, nextShowCompleted);
    }
    if (nextShowOverdue is bool) {
      if (_showOverdue != nextShowOverdue) changed = true;
      _showOverdue = nextShowOverdue;
      await prefs.setBool(taskShowOverdueKey, nextShowOverdue);
    }
    if (changed) {
      notifyListeners();
      await TaskWidgetService.refresh();
    }
  }

  void selectGroup(int? groupId) {
    _selectedGroupId = groupId;
    SharedPreferences.getInstance().then((p) async {
      if (groupId == null) {
        await p.remove('task_group_id');
      } else {
      await p.setInt('task_group_id', groupId);
      }
      await TaskWidgetService.setFilter(_view, groupId);
      await TaskWidgetService.refresh();
    });
    notifyListeners();
  }

  // ==================== 查询 ====================

  /// 全部未完成任务（按当前视图 + 分组过滤）
  List<TaskCollection> get pending {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var list = _repo.tasks
        .where((t) => !t.deleted && !t.completed)
        .where((t) =>
            _selectedGroupId == null || t.groupId == _selectedGroupId)
        .toList();

    if (!_showOverdue) {
      list = list.where((task) {
        final due = task.dueDate;
        if (due == null) return true;
        final dueDay = DateTime(due.year, due.month, due.day);
        return !dueDay.isBefore(today);
      }).toList();
    }

    // 智能视图过滤
    switch (_view) {
      case 'today':
        list = list.where((t) {
          if (t.dueDate == null) return false;
          return _isSameDay(t.dueDate!, today);
        }).toList();
        break;
      case 'upcoming3':
        list = list.where((t) {
          if (t.dueDate == null) return false;
          return !t.dueDate!.isBefore(today) &&
              t.dueDate!.isBefore(today.add(const Duration(days: 4)));
        }).toList();
        break;
      case 'upcoming7':
        list = list.where((t) {
          if (t.dueDate == null) return false;
          return !t.dueDate!.isBefore(today) &&
              t.dueDate!.isBefore(today.add(const Duration(days: 8)));
        }).toList();
        break;
    }

    // 智能排序：
    // 1. 未完成在前，已完成靠后（completed 视图内不区分）
    // 2. 逾期未完成 → 今天 → 未来 → 无日期
    // 3. 同日期内：有提醒的在前；再按创建时间倒序
    int bucket(TaskCollection t) {
      if (_view == 'completed') return 2;
      if (t.completed) return 2;
      final d = t.dueDate;
      if (d == null) return 3;
      final day = DateTime(d.year, d.month, d.day);
      final diff = day.difference(today).inDays;
      if (diff < 0) return 0;      // 逾期
      return 1;                     // 今天/未来
    }
    list.sort((a, b) {
      final ba = bucket(a), bb = bucket(b);
      if (ba != bb) return ba.compareTo(bb);
      // 同桶内：有 dueDate 的按日期升序；无 dueDate 按创建倒序
      final ad = a.dueDate, bd = b.dueDate;
      if (ad == null && bd == null) return b.createdAt.compareTo(a.createdAt);
      if (ad == null) return 1;
      if (bd == null) return -1;
      var c = ad.compareTo(bd);
      if (c != 0) return c;
      // 同日期：有提醒在前
      final aRemind = a.reminderAt != null ? 0 : 1;
      final bRemind = b.reminderAt != null ? 0 : 1;
      if (aRemind != bRemind) return aRemind.compareTo(bRemind);
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  /// 已完成任务
  List<TaskCollection> get completed => _repo.tasks
      .where((t) =>
          !t.deleted &&
          t.completed &&
          (_selectedGroupId == null || t.groupId == _selectedGroupId))
      .toList()
    ..sort((a, b) => (b.completedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
        .compareTo(a.completedAt ?? DateTime.fromMillisecondsSinceEpoch(0)));

  /// 当前视图任务；普通视图可按设置混合显示对应日期内完成的任务。
  List<TaskCollection> get visibleTasks {
    if (_view == 'completed') return completed;

    final activeTasks = pending;
    if (!_showCompleted) return activeTasks;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var completedTasks = completed;
    // 已完成任务与未完成任务使用同一套 dueDate 视图范围：
    // 视图按截止日期归属，完成状态只决定显示样式，不决定它属于哪一天。
    // 否则"昨天到期、今天才完成"的任务会因 completedAt=今天而混进今日视图。
    switch (_view) {
      case 'today':
        completedTasks = completedTasks
            .where((t) => t.dueDate != null && _isSameDay(t.dueDate!, today))
            .toList();
        break;
      case 'upcoming3':
        completedTasks = completedTasks
            .where((t) =>
                t.dueDate != null &&
                !t.dueDate!.isBefore(today) &&
                t.dueDate!.isBefore(today.add(const Duration(days: 4))))
            .toList();
        break;
      case 'upcoming7':
        completedTasks = completedTasks
            .where((t) =>
                t.dueDate != null &&
                !t.dueDate!.isBefore(today) &&
                t.dueDate!.isBefore(today.add(const Duration(days: 8))))
            .toList();
        break;
    }
    return [...activeTasks, ...completedTasks];
  }

  /// 全部任务（含已完成，不分视图）
  List<TaskCollection> get tasks => _repo.tasks
      .where((t) => !t.deleted)
      .toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  /// 按本地 ID 查询任务，供小部件等外部入口打开详情。
  TaskCollection? getById(int id) => taskById(id);

  /// 各视图计数
  int get totalCount =>
      _repo.tasks.where((t) => !t.deleted && !t.completed).length;
  int get todayCount {
    final now = DateTime.now();
    return _repo.tasks
        .where(
          (t) =>
              !t.deleted &&
              !t.completed &&
              t.dueDate != null &&
              _isSameDay(t.dueDate!, now),
        )
        .length;
  }

  int get completedCount =>
      _repo.tasks.where((t) => !t.deleted && t.completed).length;

  // ==================== 分组 ====================

  List<TaskGroup> get groups => _repo.taskGroups.toList()
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  Future<TaskGroup> addGroup(String name) async {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(name, 'name', '分组名称不能为空');
    }
    final nextSortOrder = groups.fold<int>(
      0,
      (maxOrder, group) =>
          group.sortOrder >= maxOrder ? group.sortOrder + 1 : maxOrder,
    );
    final group = TaskGroup(name: normalized, sortOrder: nextSortOrder);
    _repo.assignTaskGroupId(group);
    _repo.taskGroups.add(group);
    await _repo.persistTaskGroups();
    notifyListeners();
    return group;
  }

  Future<void> renameGroup(int id, String name) async {
    final group = groupById(id);
    if (group == null) return;
    final normalized = name.trim();
    if (normalized.isEmpty || normalized == group.name) return;
    group.name = normalized;
    group.updatedAt = DateTime.now();
    await _repo.persistTaskGroups();
    notifyListeners();
  }

  Future<void> deleteGroup(int id) async {
    final group = groupById(id);
    if (group == null) return;
    // 把该分组下的任务移回未分组
    for (final t in _repo.tasks) {
      if (!t.deleted && t.groupId == id) {
        t.groupId = null;
        t.updatedAt = DateTime.now();
      }
    }
    _repo.tombstones.add(
      SyncMetadata.tombstone(
        group.syncId,
        SyncEntityType.taskGroup,
        legacyKey: SyncMetadata.groupLegacyKey(group.name),
      ),
    );
    _repo.taskGroups.removeWhere((g) => g.id == id);
    await _repo.persistTasks();
    await _repo.persistTaskGroups();
    await _repo.persistTombstones();
    if (_selectedGroupId == id) {
      _selectedGroupId = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('task_group_id');
    }
    notifyListeners();
  }

  /// 手动排序：移动任务位置
  Future<void> reorder(int oldIndex, int newIndex) async {
    final list = pending;
    final len = list.length;
    if (oldIndex < 0 || oldIndex >= len || newIndex < 0 || newIndex > len) {
      return;
    }

    if (newIndex > oldIndex) newIndex--;
    final task = list[oldIndex];
    list.removeAt(oldIndex);
    list.insert(newIndex, task);

    final allPending = _repo.tasks
        .where((t) => !t.deleted && !t.completed)
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final visibleIds = list.map((item) => item.id).toSet();
    var visibleIndex = 0;
    for (var i = 0; i < allPending.length; i++) {
      if (visibleIds.contains(allPending[i].id)) {
        allPending[i] = list[visibleIndex++];
      }
    }

    for (var i = 0; i < allPending.length; i++) {
      allPending[i].sortOrder = i;
      allPending[i].updatedAt = DateTime.now();
    }
    await _repo.persistTasks();
    notifyListeners();
  }

  // ==================== CRUD ====================

  Future<TaskCollection> add(
    String title, {
    String? note,
    DateTime? dueDate,
    int repeatType = RepeatType.none,
    int? repeatInterval,
    int? groupId,
    bool isLunar = false,
    String? dueDatesJson,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError.value(title, 'title', '任务标题不能为空');
    }
    final nextSortOrder = tasks.fold<int>(
      0,
      (maxOrder, task) =>
          task.sortOrder >= maxOrder ? task.sortOrder + 1 : maxOrder,
    );
    final task = TaskCollection(
      title: normalizedTitle,
      note: note,
      dueDate: dueDate,
      repeatType: repeatType,
      repeatInterval: repeatInterval,
      repeatAnchorDay: dueDate?.day,
      groupId: groupId,
      isLunar: isLunar,
      sortOrder: nextSortOrder,
    );
    task.updatedAt = DateTime.now();
    task.createdAt = task.updatedAt;
    task.dueDatesJson = dueDatesJson;
    _repo.assignTaskId(task);
    _repo.tasks.add(task);
    await _repo.persistTasks();
    notifyListeners();
    await TaskWidgetService.refresh();
    return task;
  }

  /// 直接插入（云端同步用）
  Future<void> insert(TaskCollection task) async {
    // 同 syncId 已存在则沿用其本地 id，否则分配新 id
    TaskCollection? existing;
    for (final t in _repo.tasks) {
      if (t.id == task.id || (task.syncId.isNotEmpty && t.syncId == task.syncId)) {
        existing = t;
        break;
      }
    }
    final value = existing ?? task;

    // 清除与该任务相关的墓碑，使被删任务可被云端数据复活
    final legacyKey = SyncMetadata.taskLegacyKey(value);
    _repo.tombstones.removeWhere((tb) =>
        tb.entityType == SyncEntityType.task &&
        (tb.syncId == value.syncId || tb.legacyKey == legacyKey));
    value.deleted = false;
    value.deletedAt = null;
    value.updatedAt = DateTime.now();
    if (existing == null) {
      _repo.assignTaskId(value);
      _repo.tasks.add(value);
    }
    await _repo.persistTasks();
    await _repo.persistTombstones();
    notifyListeners();
    await TaskWidgetService.refresh();
  }

  /// 切换完成状态；重复任务完成后自动生成下一条
  Future<void> toggle(int id) async {
    final task = taskById(id);
    if (task == null) return;

    task.completed = !task.completed;
    final changedAt = DateTime.now();
    task.completedAt = task.completed ? changedAt : null;
    task.updatedAt = changedAt;
    final dateSequenceJson = task.dueDatesJson;

    // 多选日期序列：完成后自动创建下一天任务
    var createdNextDate = false;
    if (task.completed && dateSequenceJson != null && dateSequenceJson.isNotEmpty) {
      task.dueDatesJson = null; // 清空当前任务的日期序列
      try {
        final dates = (jsonDecode(dateSequenceJson) as List)
            .map((e) => DateTime.parse(e as String))
            .toList()
          ..sort();
        final remaining = dates
            .where(
              (date) => task.dueDate == null || date.isAfter(task.dueDate!),
            )
            .toList(growable: false);
        if (remaining.isNotEmpty) {
          final nextTask = _copyForNextDueDate(task, remaining.first);
          nextTask.dueDatesJson = jsonEncode(
            remaining.map((d) => d.toIso8601String()).toList(),
          );
          _repo.assignTaskId(nextTask);
          _repo.tasks.add(nextTask);
          createdNextDate = true;
        }
      } catch (_) {
        // 损坏的日期序列不应阻止当前任务完成。
      }
    }

    // 重复任务完成后自动生成下一条
    if (task.completed && !createdNextDate && task.repeatType != RepeatType.none) {
      final next = TaskRecurrence.nextDueDate(task);
      if (next != null) {
        final nextTask = _copyForNextDueDate(task, next);
        _repo.assignTaskId(nextTask);
        _repo.tasks.add(nextTask);
      }
    }

    // 撤销完成：回收自动生成的子任务（仅当子任务未被编辑过）
    if (!task.completed) {
      _reclaimRolledOverChildren(task);
    }

    await _repo.persistTasks();
    notifyListeners();
    await TaskWidgetService.refresh();
  }

  /// 撤销完成时，回收由本任务自动滚出来的整条子链。
  ///
  /// 场景：每天刷牙，连续完成了 1/2/3 号，每完成一天自动生成下一天。
  /// 现在用户撤销 2 号的完成 → 2 号恢复未完成；3 号（已完成）和 4 号（未完成）
  /// 都是从 2 号滚出来的，应当整条删除，否则会出现"2 号和 4 号都未完成"的重复。
  ///
  /// 规则：只回收"未被用户编辑过"的子任务（标题/备注/分组/重复规则都和母任务一致）。
  /// 一旦某个子任务被编辑过，停在它这里，不递归它的后代。
  void _reclaimRolledOverChildren(TaskCollection parent) {
    final toRemove = <TaskCollection>[];
    void collect(TaskCollection p) {
      final direct = _repo.tasks
          .where((t) => !t.deleted && t.rolledOverFrom == p.syncId)
          .toList();
      for (final child in direct) {
        final untouched =
            child.title == parent.title &&
            child.note == parent.note &&
            child.groupId == parent.groupId &&
            child.repeatType == parent.repeatType &&
            child.isLunar == parent.isLunar;
        if (!untouched) continue;
        toRemove.add(child);
        collect(child); // 递归后代
      }
    }
    collect(parent);
    for (final t in toRemove) {
      _addTaskTombstone(t);
      _repo.tasks.removeWhere((x) => x.id == t.id);
    }
  }

  Future<void> updateTitle(int id, String title) async {
    final task = taskById(id);
    if (task == null) return;
    final normalized = title.trim();
    if (normalized.isEmpty || normalized == task.title) return;
    task.title = normalized;
    task.updatedAt = DateTime.now();
    await _repo.persistTasks();
    notifyListeners();
    await TaskWidgetService.refresh();
  }

  Future<void> updateNote(int id, String? note) async {
    final task = taskById(id);
    if (task == null) return;
    task.note = note;
    task.updatedAt = DateTime.now();
    await _repo.persistTasks();
    notifyListeners();
  }

  /// 更新任务完整信息（编辑对话框用）
  Future<void> updateTask(
    int id, {
    String? title,
    String? note,
    DateTime? dueDate,
    int? repeatType,
    int? repeatInterval,
    int? groupId,
    bool? isLunar,
    String? dueDatesJson,
    bool? completed,
  }) async {
    final task = taskById(id);
    if (task == null) return;
    final normalizedTitle = title?.trim();
    if (normalizedTitle != null && normalizedTitle.isNotEmpty) {
      task.title = normalizedTitle;
    }
    task.note = note;
    task.dueDate = dueDate;
    if (repeatType != null) task.repeatType = repeatType;
    task.repeatInterval = repeatInterval;
    task.groupId = groupId;
    if (isLunar != null) task.isLunar = isLunar;
    task.dueDatesJson = dueDatesJson;
    if (completed != null && completed != task.completed) {
      task.completed = completed;
      task.completedAt = completed ? DateTime.now() : null;
    }
    task.updatedAt = DateTime.now();
    await _repo.persistTasks();
    notifyListeners();
  }

  Future<void> delete(int id) async {
    final task = taskById(id);
    if (task == null || task.deleted) return;
    _addTaskTombstone(task);
    _repo.tasks.removeWhere((item) => item.id == id);
    await _repo.persistTasks();
    await _repo.persistTombstones();
    notifyListeners();
  }

  Future<void> batchDelete(Iterable<int> ids) async {
    final values = ids.toList(growable: false);
    if (values.isEmpty) return;
    final idSet = values.toSet();
    for (final task in _repo.tasks) {
      if (idSet.contains(task.id)) {
        _addTaskTombstone(task);
      }
    }
    _repo.tasks.removeWhere((task) => idSet.contains(task.id));
    await _repo.persistTasks();
    await _repo.persistTombstones();
    notifyListeners();
  }

  void _addTaskTombstone(TaskCollection task) {
    final exists = _repo.tombstones.any(
      (tb) => tb.entityType == SyncEntityType.task && tb.syncId == task.syncId,
    );
    if (!exists) {
      _repo.tombstones.add(
        SyncMetadata.tombstone(
          task.syncId,
          SyncEntityType.task,
          legacyKey: SyncMetadata.taskLegacyKey(task),
        ),
      );
    }
  }

  Future<void> batchMoveToGroup(Iterable<int> ids, int? groupId) async {
    final values = ids.toList(growable: false);
    if (values.isEmpty) return;
    final idSet = values.toSet();
    for (final task in _repo.tasks) {
      if (idSet.contains(task.id)) {
        task.groupId = groupId;
        task.updatedAt = DateTime.now();
      }
    }
    await _repo.persistTasks();
    notifyListeners();
  }

  Future<void> clearCompleted() async {
    final ids = _repo.tasks
        .where((t) => !t.deleted && t.completed)
        .map((t) => t.id)
        .toList();
    await batchDelete(ids);
  }

  // ==================== 工具 ====================

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  TaskCollection _copyForNextDueDate(TaskCollection task, DateTime dueDate) {
    final reminderAt = task.reminderAt;
    final nextReminderAt = reminderAt != null && task.dueDate != null
        ? dueDate.add(reminderAt.difference(task.dueDate!))
        : reminderAt;
    return TaskCollection(
      title: task.title,
      note: task.note,
      dueDate: dueDate,
      repeatType: task.repeatType,
      repeatInterval: task.repeatInterval,
      repeatAnchorDay: task.repeatAnchorDay ?? task.dueDate?.day,
      groupId: task.groupId,
      isLunar: task.isLunar,
      reminderAt: nextReminderAt,
      sortOrder: task.sortOrder,
    )..rolledOverFrom = task.syncId;
  }

  // ==================== 远程增量同步（按 syncId + updatedAt LWW）====================

  TaskGroup? groupBySyncId(String syncId) {
    for (final g in _repo.taskGroups) {
      if (g.syncId == syncId) return g;
    }
    return null;
  }

  TaskCollection? taskBySyncId(String syncId) {
    for (final t in _repo.tasks) {
      if (t.syncId == syncId) return t;
    }
    return null;
  }

  /// 把远程分组 syncId 解析成本地分组 id；分组尚未到达时返回 null。
  int? localGroupIdFor(String? groupSyncId) {
    if (groupSyncId == null || groupSyncId.isEmpty) return null;
    return groupBySyncId(groupSyncId)?.id;
  }

  /// 本地任务 id -> 所属分组的 syncId（推送时翻译用）。
  String? groupSyncIdOf(int? groupId) {
    if (groupId == null) return null;
    return groupById(groupId)?.syncId;
  }

  /// 远程分组 upsert（LWW：远程 updatedAt 更新才覆盖）。
  Future<void> upsertRemoteGroup(Map<String, dynamic> json) async {
    final incoming = BackupEntityCodec.taskGroupFromJson(json);
    final tombstone = _repo.tombstones.where(
      (tb) => tb.entityType == SyncEntityType.taskGroup &&
          tb.syncId == incoming.syncId,
    ).firstOrNull;
    if (tombstone != null &&
        !incoming.updatedAt.isAfter(tombstone.deletedAt)) {
      return;
    }
    final existing = groupBySyncId(incoming.syncId);
    if (existing != null) {
      if (!incoming.updatedAt.isAfter(existing.updatedAt)) return;
      existing
        ..name = incoming.name
        ..sortOrder = incoming.sortOrder
        ..colorTag = incoming.colorTag
        ..createdAt = incoming.createdAt
        ..updatedAt = incoming.updatedAt;
    } else {
      _repo.assignTaskGroupId(incoming);
      _repo.taskGroups.add(incoming);
    }
    await _repo.persistTaskGroups();
    // 分组刚到：把之前引用它、暂未解析的任务回填到本地分组。
    final changed = <TaskCollection>[];
    for (final t in _repo.tasks) {
      if (t.pendingGroupSyncId == incoming.syncId) {
        t.groupId = incoming.id;
        t.pendingGroupSyncId = null;
        changed.add(t);
      }
    }
    if (changed.isNotEmpty) await _repo.persistTasks();
  }

  /// 远程任务 upsert（LWW）。payload 里的 groupSyncId 已由拉取方先解析。
  Future<void> upsertRemoteTask(Map<String, dynamic> json, int? localGroupId) async {
    final incoming = BackupEntityCodec.taskFromJson(json);
    final tombstone = _repo.tombstones.where(
      (tb) => tb.entityType == SyncEntityType.task && tb.syncId == incoming.syncId,
    ).firstOrNull;
    if (tombstone != null && !incoming.deleted &&
        !incoming.updatedAt.isAfter(tombstone.deletedAt)) {
      return;
    }
    incoming.groupId = localGroupId;
    // 分组尚未同步到时先记住它的 syncId，分组到达后回填。
    incoming.pendingGroupSyncId =
        localGroupId == null ? json['groupSyncId'] as String? : null;
    if (incoming.deleted) {
      // 删除指令到达即删，不参与时钟比较（避免设备时钟不一致导致删不掉）。
      await removeRemoteTask(incoming.syncId, deletedAt: incoming.deletedAt);
      return;
    }
    final existing = taskBySyncId(incoming.syncId);
    if (existing != null) {
      if (!incoming.updatedAt.isAfter(existing.updatedAt)) return;
      DataManagerStatic.copyTaskInto(existing, incoming);
      existing.groupId = localGroupId;
      existing.pendingGroupSyncId = incoming.pendingGroupSyncId;
    } else {
      _repo.assignTaskId(incoming);
      _repo.tasks.add(incoming);
    }
    await _repo.persistTasks();
  }

  /// 远程删除：直接移除任务，只保留 tombstone 防止旧数据复活。
  Future<void> removeRemoteTask(String syncId, {DateTime? deletedAt}) async {
    final task = taskBySyncId(syncId);
    final at = deletedAt ?? DateTime.now().toUtc();
    final hasTombstone = _repo.tombstones.any(
      (tb) => tb.entityType == SyncEntityType.task && tb.syncId == syncId,
    );
    if (!hasTombstone) {
      _repo.tombstones.add(
        SyncTombstone(
          syncId: syncId,
          entityType: SyncEntityType.task,
          deletedAt: at,
        ),
      );
      await _repo.persistTombstones();
    }
    if (task != null) {
      _repo.tasks.removeWhere((item) => item.syncId == syncId);
      await _repo.persistTasks();
    }
    notifyListeners();
  }

  /// 远程删除分组：把分组下任务移回未分组后删除。
  Future<void> removeRemoteTaskGroup(String syncId) async {
    final group = groupBySyncId(syncId);
    if (group == null) {
      if (!_repo.tombstones.any((tb) =>
          tb.entityType == SyncEntityType.taskGroup && tb.syncId == syncId)) {
        _repo.tombstones.add(SyncMetadata.tombstone(syncId, SyncEntityType.taskGroup));
        await _repo.persistTombstones();
      }
      return;
    }
    final gid = group.id;
    for (final t in _repo.tasks) {
      if (t.groupId == gid) t.groupId = null;
    }
    _repo.taskGroups.removeWhere((g) => g.id == gid);
    if (!_repo.tombstones.any((tb) =>
        tb.entityType == SyncEntityType.taskGroup && tb.syncId == syncId)) {
      _repo.tombstones.add(SyncMetadata.tombstone(syncId, SyncEntityType.taskGroup));
      await _repo.persistTombstones();
    }
    await _repo.persistTasks();
    await _repo.persistTaskGroups();
  }
}

/// 供 data_manager 复用的字段拷贝（避免循环导入）。
class DataManagerStatic {
  static void copyTaskInto(TaskCollection existing, TaskCollection t) {
    existing
      ..title = t.title
      ..note = t.note
      ..completed = t.completed
      ..deleted = t.deleted
      ..deletedAt = t.deletedAt
      ..createdAt = t.createdAt
      ..updatedAt = t.updatedAt
      ..completedAt = t.completedAt
      ..dueDate = t.dueDate
      ..repeatType = t.repeatType
      ..repeatInterval = t.repeatInterval
      ..repeatAnchorDay = t.repeatAnchorDay
      ..groupId = t.groupId
      ..isLunar = t.isLunar
      ..reminderAt = t.reminderAt
      ..dueDatesJson = t.dueDatesJson
      ..sortOrder = t.sortOrder;
  }
}
