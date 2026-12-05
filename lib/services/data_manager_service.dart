import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import '../models/note_collection.dart';
import '../models/task_collection.dart';
import '../models/sync_tombstone.dart';
import 'app_settings_service.dart';
import 'app_usage_service.dart';
import 'backup_snapshot_validator.dart';
import 'backup_entity_codec.dart';
import 'clipboard_history_service.dart';
import 'custom_folder_service.dart';
import 'dashboard_settings_service.dart';
import 'exercise_reminder_service.dart';
import 'json_repo.dart';
import 'local_safety_backup_service.dart';
import 'note_service.dart';
import 'search_settings_service.dart';
import 'sync_metadata.dart';
import 'task_service.dart';
import 'theme_service.dart';

/// 导入方式
enum ImportMode {
  /// 智能恢复：幂等去重，本地数据优先，绝不静默删除。
  smart,

  /// 覆盖：校验并创建安全备份后，以目标快照替换当前数据。
  overwrite,
}

/// 本地数据管理：导出备份 / 导入恢复 / 清除全部数据
class DataManagerService {
  DataManagerService._();
  static final DataManagerService instance = DataManagerService._();

  JsonRepo get _repo => JsonRepo.instance;

  /// 参与导出与清除的偏好设置 key
  static const List<String> _settingsKeys = [
    'theme_mode',
    'clipboard_click_behavior',
    'clipboard_max_count',
    'note_click_behavior',
    'toggle_hotkey',
    'rest_background',
    'random_bg_exclude',
    'show_tray',
    'search_hint_text',
    'search_enabled_sources',
    'dashboard_tab_settings',
    'task_view',
    'task_sort_by',
    'task_show_completed',
    'task_show_overdue',
    'custom_folders',
    'exercise_reminder_settings',
    'exercise_reminder_state',
    'cloud_sync_interval_minutes',
  ];

  /// 其余需要一并清除的运行时/历史数据 key（含前缀匹配）
  static const List<String> _extraClearKeys = [
    'task_group_id',
    'search_history',
    'recent_opened_apps',
    'apexfast_clipboard_history',
    'exercise_reminder_settings',
    'exercise_reminder_state',
    'last_sync_time',
    'random_bg_pool',
  ];

  /// 导出：把任务/笔记/分组/使用记录/剪贴板/设置打包为 JSON 文件。
  Future<({bool ok, String message})> exportAll() async {
    final now = DateTime.now();
    final stamp =
        '${now.year}${_two(now.month)}${_two(now.day)}'
        '_${_two(now.hour)}${_two(now.minute)}';
    final location = await getSaveLocation(
      suggestedName: 'apexfast_备份_$stamp.json',
      acceptedTypeGroups: const [
        XTypeGroup(label: 'JSON 备份', extensions: ['json']),
      ],
    );
    if (location == null) return (ok: false, message: '已取消导出');

    try {
      await AppUsageService.instance.flush();
      final data = await _collectData();
      final file = File(location.path);
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(data),
        flush: true,
      );
      return (ok: true, message: '已导出到：${location.path}');
    } catch (e) {
      return (ok: false, message: '导出失败：$e');
    }
  }

  /// 收集本地全量数据快照（供云端同步复用）。
  Future<Map<String, dynamic>> collectSnapshot() async {
    await AppUsageService.instance.flush();
    return _collectData();
  }

  /// 应用一份全量快照到本地（云端恢复复用）。
  /// [snapshot] 为 [collectSnapshot] 产出的完整对象；支持智能恢复或覆盖恢复。
  Future<({bool ok, String message})> applySnapshot(
    Map<String, dynamic> snapshot, {
    required ImportMode mode,
  }) async {
    try {
      final payload = BackupSnapshotValidator.validate(snapshot);
      return await _applyValidatedPayload(payload, mode: mode);
    } catch (e) {
      return (ok: false, message: '恢复失败：$e');
    }
  }

  /// 导入：从 JSON 备份文件恢复数据。
  /// 智能恢复会幂等去重；覆盖恢复会先创建安全备份再替换本地数据。
  Future<({bool ok, String message})> importFromFile({
    ImportMode mode = ImportMode.smart,
  }) async {
    final picked = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'JSON 备份', extensions: ['json']),
      ],
    );
    if (picked == null) return (ok: false, message: '已取消导入');

    try {
      final file = File(picked.path);
      if (!await file.exists()) return (ok: false, message: '备份文件不存在');
      if (await file.length() > BackupSnapshotValidator.maxImportBytes) {
        return (ok: false, message: '备份文件超过 50 MB，已拒绝导入');
      }
      final text = await file.readAsString();
      final data = jsonDecode(text) as Map<String, dynamic>;
      final payload = BackupSnapshotValidator.validate(data);
      return await _applyValidatedPayload(payload, mode: mode);
    } catch (e) {
      return (ok: false, message: '导入失败：$e');
    }
  }

  Future<({bool ok, String message})> _applyValidatedPayload(
    Map<String, dynamic> payload, {
    required ImportMode mode,
  }) async {
    final before = await collectSnapshot();
    final safetyPath = await LocalSafetyBackupService.save(before);
    AppUsageService.instance.stopTracking();
    ClipboardHistoryService.instance.stopWatching();
    try {
      if (mode == ImportMode.smart) {
        await _mergeData(payload);
      } else {
        await _restoreData(payload);
      }
      return (
        ok: true,
        message: mode == ImportMode.smart ? '智能恢复完成，已自动去重' : '覆盖恢复完成，可从安全备份撤销',
      );
    } catch (error) {
      try {
        final rollbackPayload = BackupSnapshotValidator.validate(before);
        await _restoreData(rollbackPayload);
        return (ok: false, message: '恢复失败，已自动回滚：$error');
      } catch (rollbackError) {
        return (
          ok: false,
          message: '恢复与自动回滚均失败。安全备份：$safetyPath；错误：$rollbackError',
        );
      }
    } finally {
      AppUsageService.instance.startTracking();
      ClipboardHistoryService.instance.startWatching();
    }
  }

  /// 清除全部本地数据：清空数据库、历史与偏好设置。
  Future<({bool ok, String message})> clearAllData() async {
    try {
      await _repo.clearAll();
      await _clearPreferences();
      await _reloadServices();
      return (ok: true, message: '已清除全部数据');
    } catch (e) {
      return (ok: false, message: '清除失败：$e');
    }
  }

  /// 重启应用（清除数据后调用，使各服务以全新状态重新初始化）
  Future<void> restartApp() async {
    try {
      final exe = Platform.resolvedExecutable;
      await Process.start(exe, [], mode: ProcessStartMode.normal);
    } catch (_) {}
    try {
      await windowManager.destroy();
    } catch (_) {}
    exit(0);
  }

  // ==================== 收集 ====================

  Future<Map<String, dynamic>> _collectData() async {
    final prefs = await SharedPreferences.getInstance();

    final settings = <String, dynamic>{};
    for (final key in _settingsKeys) {
      final v = prefs.get(key);
      if (v != null) settings[key] = v;
    }

    return {
      'app': 'apexfast',
      'version': BackupSnapshotValidator.currentVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'data': {
        'taskCollections':
            _repo.tasks.map(BackupEntityCodec.taskToJson).toList(),
        'taskGroups':
            _repo.taskGroups.map(BackupEntityCodec.taskGroupToJson).toList(),
        'noteCollections':
            _repo.notes.map(BackupEntityCodec.noteToJson).toList(),
        'noteGroups':
            _repo.noteGroups.map(BackupEntityCodec.noteGroupToJson).toList(),
        'syncTombstones':
            _repo.tombstones.map(BackupEntityCodec.tombstoneToJson).toList(),
        // 剪贴板历史、应用使用记录仅本地保留，不参与云同步
        'settings': settings,
      },
    };
  }

  // ==================== 恢复 ====================

  Future<void> _restoreData(Map<String, dynamic> payload) async {
    final taskGroups = (payload['taskGroups'] as List? ?? [])
        .map(
          (e) => BackupEntityCodec.taskGroupFromJson(e as Map<String, dynamic>),
        )
        .toList();
    final noteGroups = (payload['noteGroups'] as List? ?? [])
        .map(
          (e) => BackupEntityCodec.noteGroupFromJson(e as Map<String, dynamic>),
        )
        .toList();
    final tasks = (payload['taskCollections'] as List? ?? [])
        .map((e) => BackupEntityCodec.taskFromJson(e as Map<String, dynamic>))
        .toList();
    final notes = (payload['noteCollections'] as List? ?? [])
        .map((e) => BackupEntityCodec.noteFromJson(e as Map<String, dynamic>))
        .toList();
    // appUsageRecords 仅本地，不从云端恢复也不清理本地记录
    final tombstones = (payload['syncTombstones'] as List? ?? [])
        .map(
          (e) => BackupEntityCodec.tombstoneFromJson(e as Map<String, dynamic>),
        )
        .toList();

    _repo.taskGroups
      ..clear()
      ..addAll(taskGroups);
    _repo.noteGroups
      ..clear()
      ..addAll(noteGroups);
    _repo.tasks
      ..clear()
      ..addAll(tasks);
    _repo.notes
      ..clear()
      ..addAll(notes);
    _repo.tombstones
      ..clear()
      ..addAll(tombstones);
    _repo.recomputeIds();

    await _repo.persistTaskGroups();
    await _repo.persistNoteGroups();
    await _repo.persistTasks();
    await _repo.persistNotes();
    await _repo.persistTombstones();

    // 设置
    final prefs = await SharedPreferences.getInstance();
    for (final key in _settingsKeys) {
      await prefs.remove(key);
    }
    await prefs.remove('random_bg_pool');
    final settings = Map<String, dynamic>.from(
      payload['settings'] as Map? ?? const {},
    );
    for (final e in settings.entries) {
      await _writePreference(prefs, e.key, e.value);
    }

    await _reloadServices();
  }

  // ==================== 智能恢复 ====================

  Future<void> _mergeData(Map<String, dynamic> payload) async {
    // 墓碑先合并并应用。较新的本地编辑不会被较旧删除覆盖。
    final tombstoneByKey = <String, SyncTombstone>{
      for (final item in _repo.tombstones) _tombstoneKey(item): item,
    };
    for (final raw in payload['syncTombstones'] as List? ?? []) {
      final incoming = BackupEntityCodec.tombstoneFromJson(
        raw as Map<String, dynamic>,
      );
      if (incoming.syncId.isEmpty || incoming.entityType.isEmpty) continue;
      final key = _tombstoneKey(incoming);
      final current = tombstoneByKey[key];
      if (current == null || incoming.deletedAt.isAfter(current.deletedAt)) {
        tombstoneByKey[key] = incoming;
      }
    }
    // 重写墓碑列表
    _repo.tombstones
      ..clear()
      ..addAll(tombstoneByKey.values);
    await _applyTombstones(tombstoneByKey.values);

    // UUID 优先；旧快照回退到名称或创建时间特征。
    final taskGroupIdMap = <int, int>{};
    for (final j in payload['taskGroups'] as List? ?? []) {
      final g = BackupEntityCodec.taskGroupFromJson(j as Map<String, dynamic>);
      final oldId = g.id;
      if (_isTombstoned(
        tombstoneByKey,
        SyncEntityType.taskGroup,
        g.syncId,
        g.updatedAt,
        legacyKey: SyncMetadata.groupLegacyKey(g.name),
      )) {
        continue;
      }
      final normalizedName = g.name.trim().toLowerCase();
      final existing = _repo.taskGroups.where((item) {
        return item.syncId == g.syncId ||
            item.name.trim().toLowerCase() == normalizedName;
      }).firstOrNull;
      if (existing != null) {
        taskGroupIdMap[oldId] = existing.id;
        if (g.updatedAt.isAfter(existing.updatedAt)) {
          existing
            ..name = g.name
            ..sortOrder = g.sortOrder
            ..colorTag = g.colorTag
            ..createdAt = g.createdAt
            ..updatedAt = DateTime.now();
        }
      } else {
        _repo.assignTaskGroupId(g);
        _repo.taskGroups.add(g);
        taskGroupIdMap[oldId] = g.id;
      }
    }

    final noteGroupIdMap = <int, int>{};
    for (final j in payload['noteGroups'] as List? ?? []) {
      final g = BackupEntityCodec.noteGroupFromJson(j as Map<String, dynamic>);
      final oldId = g.id;
      if (_isTombstoned(
        tombstoneByKey,
        SyncEntityType.noteGroup,
        g.syncId,
        g.updatedAt,
        legacyKey: SyncMetadata.groupLegacyKey(g.name),
      )) {
        continue;
      }
      final normalizedName = g.name.trim().toLowerCase();
      final existing = _repo.noteGroups.where((item) {
        return item.syncId == g.syncId ||
            item.name.trim().toLowerCase() == normalizedName;
      }).firstOrNull;
      if (existing != null) {
        noteGroupIdMap[oldId] = existing.id;
        if (g.updatedAt.isAfter(existing.updatedAt)) {
          existing
            ..name = g.name
            ..sortOrder = g.sortOrder
            ..colorTag = g.colorTag
            ..createdAt = g.createdAt
            ..updatedAt = DateTime.now();
        }
      } else {
        _repo.assignNoteGroupId(g);
        _repo.noteGroups.add(g);
        noteGroupIdMap[oldId] = g.id;
      }
    }

    for (final j in payload['taskCollections'] as List? ?? []) {
      final json = j as Map<String, dynamic>;
      final t = BackupEntityCodec.taskFromJson(json);
      if (_isTombstoned(
        tombstoneByKey,
        SyncEntityType.task,
        t.syncId,
        t.updatedAt,
        legacyKey: SyncMetadata.taskLegacyKey(t),
      )) {
        continue;
      }
      if (t.groupId != null) t.groupId = taskGroupIdMap[t.groupId];
      final existing = _findTaskMatch(
        _repo.tasks,
        t,
        hasSyncId:
            json['syncId'] is String && (json['syncId'] as String).isNotEmpty,
      );
      if (existing == null) {
        _repo.assignTaskId(t);
        _repo.tasks.add(t);
      } else if (t.updatedAt.isAfter(existing.updatedAt)) {
        _copyTaskInto(existing, t);
      }
    }

    for (final j in payload['noteCollections'] as List? ?? []) {
      final n = BackupEntityCodec.noteFromJson(j as Map<String, dynamic>);
      if (_isTombstoned(
        tombstoneByKey,
        SyncEntityType.note,
        n.syncId,
        n.updatedAt,
        legacyKey: SyncMetadata.noteLegacyKey(n),
      )) {
        continue;
      }
      if (n.groupId != null) n.groupId = noteGroupIdMap[n.groupId];
      final existing = _repo.notes.where((item) {
        return item.syncId == n.syncId ||
            _noteMergeKey(item) == _noteMergeKey(n);
      }).firstOrNull;
      if (existing == null) {
        _repo.assignNoteId(n);
        _repo.notes.add(n);
      } else if (n.updatedAt.isAfter(existing.updatedAt)) {
        existing
          ..title = n.title
          ..content = n.content
          ..groupId = n.groupId
          ..pinned = n.pinned
          ..colorTag = n.colorTag
          ..deleted = n.deleted
          ..useCount = n.useCount > existing.useCount
              ? n.useCount
              : existing.useCount
          ..lastUsedAt = n.lastUsedAt
          ..sortOrder = n.sortOrder
          ..createdAt = n.createdAt
          ..updatedAt = n.updatedAt;
      }
    }

    await _repo.persistTaskGroups();
    await _repo.persistNoteGroups();
    await _repo.persistTasks();
    await _repo.persistNotes();
    await _repo.persistTombstones();

    // ---- 设置：待办显示设置以云端为准，其余设置保留当前设备值 ----
    final prefs = await SharedPreferences.getInstance();
    final settings = Map<String, dynamic>.from(
      payload['settings'] as Map? ?? const {},
    );
    for (final e in settings.entries) {
      if (!TaskService.taskSyncSettingKeys.contains(e.key) &&
          prefs.get(e.key) != null) {
        continue;
      }
      await _writePreference(prefs, e.key, e.value);
    }

    await _reloadServices();
  }

  /// 用入站任务字段覆盖本地任务（保留本地 id/syncId）。
  static void _copyTaskInto(TaskCollection existing, TaskCollection t) {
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
      ..groupId = t.groupId
      ..isLunar = t.isLunar
      ..reminderAt = t.reminderAt
      ..dueDatesJson = t.dueDatesJson
      ..sortOrder = t.sortOrder;
  }

  Future<void> _clearPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final all = prefs.getKeys().toList();
    final toRemove = <String>[];
    for (final key in all) {
      if (_settingsKeys.contains(key) ||
          _extraClearKeys.contains(key) ||
          key.startsWith('app_usage_data')) {
        toRemove.add(key);
      }
    }
    for (final key in toRemove) {
      await prefs.remove(key);
    }
  }

  /// 刷新各服务内存状态，使 UI 立即反映数据变化。
  Future<void> _reloadServices() async {
    await TaskService.instance.reloadSettings();
    NoteService.instance.refresh();
    ClipboardHistoryService.instance.reload();
    await ThemeService.instance.init();
    await AppSettingsService.instance.init();
    await AppSettingsService.instance.registerToggleHotKey();
    await SearchSettingsService.instance.init();
    await CustomFolderService.instance.init();
    await ExerciseReminderService.instance.init();
    await DashboardSettingsService.instance.reload();
    await AppUsageService.instance.reload();
  }

  Future<void> _writePreference(
    SharedPreferences prefs,
    String key,
    dynamic value,
  ) async {
    if (value is String) {
      await prefs.setString(key, value);
    } else if (value is int) {
      await prefs.setInt(key, value);
    } else if (value is bool) {
      await prefs.setBool(key, value);
    } else if (value is double) {
      await prefs.setDouble(key, value);
    } else if (value is List && value.every((item) => item is String)) {
      await prefs.setStringList(key, value.cast<String>());
    }
  }

  static TaskCollection? _findTaskMatch(
    List<TaskCollection> existingTasks,
    TaskCollection incoming, {
    required bool hasSyncId,
  }) {
    if (hasSyncId) {
      return existingTasks
          .where((item) => item.syncId == incoming.syncId)
          .firstOrNull;
    }
    final legacyKey = SyncMetadata.taskLegacyKey(incoming);
    return existingTasks.where((item) {
      return SyncMetadata.taskLegacyKey(item) == legacyKey;
    }).firstOrNull;
  }

  static String _noteMergeKey(NoteCollection note) =>
      '${note.createdAt.toUtc().toIso8601String()}|${note.title.trim().toLowerCase()}';

  static String _tombstoneKey(SyncTombstone value) =>
      '${value.entityType}|${value.syncId}';

  static bool _isTombstoned(
    Map<String, SyncTombstone> tombstones,
    String entityType,
    String syncId,
    DateTime updatedAt, {
    String? legacyKey,
  }) {
    final tombstone =
        tombstones['$entityType|$syncId'] ??
        tombstones.values.where((value) {
          return value.entityType == entityType &&
              legacyKey != null &&
              value.legacyKey == legacyKey;
        }).firstOrNull;
    return tombstone != null && !tombstone.deletedAt.isBefore(updatedAt);
  }

  Future<void> _applyTombstones(
    Iterable<SyncTombstone> tombstones,
  ) async {
    for (final value in tombstones) {
      switch (value.entityType) {
        case SyncEntityType.task:
          var item = _repo.tasks
              .where((task) => task.syncId == value.syncId)
              .firstOrNull;
          item ??= _repo.tasks.where((task) {
            return value.legacyKey != null &&
                SyncMetadata.taskLegacyKey(task) == value.legacyKey;
          }).firstOrNull;
          if (item != null && !value.deletedAt.isBefore(item.updatedAt)) {
            item.deleted = true;
            item.deletedAt = value.deletedAt;
            item.updatedAt = value.deletedAt;
          }
          continue;
        case SyncEntityType.note:
          var item = _repo.notes
              .where((note) => note.syncId == value.syncId)
              .firstOrNull;
          item ??= _repo.notes.where((note) {
            return value.legacyKey != null &&
                SyncMetadata.noteLegacyKey(note) == value.legacyKey;
          }).firstOrNull;
          if (item != null && !value.deletedAt.isBefore(item.updatedAt)) {
            final noteId = item.id;
            _repo.notes.removeWhere((note) => note.id == noteId);
          }
          continue;
        case SyncEntityType.taskGroup:
          var group = _repo.taskGroups
              .where((g) => g.syncId == value.syncId)
              .firstOrNull;
          group ??= _repo.taskGroups.where((g) {
            return value.legacyKey != null &&
                SyncMetadata.groupLegacyKey(g.name) == value.legacyKey;
          }).firstOrNull;
          if (group != null && !value.deletedAt.isBefore(group.updatedAt)) {
            final groupId = group.id;
            for (final task in _repo.tasks) {
              if (!task.deleted && task.groupId == groupId) {
                task.groupId = null;
                task.updatedAt = value.deletedAt;
              }
            }
            _repo.taskGroups.removeWhere((g) => g.id == groupId);
          }
          continue;
        case SyncEntityType.noteGroup:
          var group = _repo.noteGroups
              .where((g) => g.syncId == value.syncId)
              .firstOrNull;
          group ??= _repo.noteGroups.where((g) {
            return value.legacyKey != null &&
                SyncMetadata.groupLegacyKey(g.name) == value.legacyKey;
          }).firstOrNull;
          if (group != null && !value.deletedAt.isBefore(group.updatedAt)) {
            final groupId = group.id;
            for (final note in _repo.notes) {
              if (note.groupId == groupId) {
                note.groupId = null;
                note.updatedAt = value.deletedAt;
              }
            }
            _repo.noteGroups.removeWhere((g) => g.id == groupId);
          }
          continue;
      }
    }
    await _repo.persistTasks();
    await _repo.persistTaskGroups();
    await _repo.persistNotes();
    await _repo.persistNoteGroups();
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
}
