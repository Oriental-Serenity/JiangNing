import '../models/app_usage_record.dart';
import '../models/note_collection.dart';
import '../models/note_group.dart';
import '../models/sync_tombstone.dart';
import '../models/task_collection.dart';
import '../models/task_group.dart';
import 'package:lunar/lunar.dart';

abstract final class BackupEntityCodec {
  static Map<String, dynamic> taskToJson(TaskCollection value) => {
    'id': value.id,
    'syncId': value.syncId,
    'title': value.title,
    'note': value.note,
    'completed': value.completed,
    'deleted': value.deleted,
    'deletedAt': value.deletedAt?.toIso8601String(),
    'createdAt': value.createdAt.toIso8601String(),
    'updatedAt': value.updatedAt.toIso8601String(),
    'completedAt': value.completedAt?.toIso8601String(),
    'dueDate': value.dueDate?.toIso8601String(),
    'dueLabel': _taskDueLabel(value),
    'repeatType': value.repeatType,
    'repeatInterval': value.repeatInterval,
    'repeatAnchorDay': value.repeatAnchorDay,
    'groupId': value.groupId,
    'pendingGroupSyncId': value.pendingGroupSyncId,
    'isLunar': value.isLunar,
    'reminderAt': value.reminderAt?.toIso8601String(),
    'dueDatesJson': value.dueDatesJson,
    'sortOrder': value.sortOrder,
    'rolledOverFrom': value.rolledOverFrom,
  };

  static String _taskDueLabel(TaskCollection task) {
    final d = task.dueDate;
    if (d == null) return '';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = day.difference(today).inDays;
    String label;
    if (task.isLunar) {
      final lunar = Lunar.fromSolar(Solar.fromYmd(d.year, d.month, d.day));
      final festivals = lunar.getFestivals();
      label = festivals.isNotEmpty ? festivals.first : '农历${lunar.getDayInChinese()}';
    } else if (diff == 0) {
      label = '今天';
    } else if (diff == -1) {
      label = '昨天';
    } else if (diff == 1) {
      label = '明天';
    } else {
      label = '${d.month}月${d.day}日';
    }
    if (d.hour != 0 || d.minute != 0) {
      label += ' ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    }
    return label;
  }

  static TaskCollection taskFromJson(Map<String, dynamic> json) {
    final value = TaskCollection(
      title: json['title'] as String? ?? '',
      note: json['note'] as String?,
      dueDate: date(json['dueDate']),
      repeatType: json['repeatType'] as int? ?? 0,
      repeatInterval: json['repeatInterval'] as int?,
      repeatAnchorDay: json['repeatAnchorDay'] as int?,
      groupId: json['groupId'] as int?,
      isLunar: json['isLunar'] as bool? ?? false,
      reminderAt: date(json['reminderAt']),
      sortOrder: json['sortOrder'] as int? ?? 0,
    );
    value.id = json['id'] as int? ?? 0;
    _restoreSyncId(value, json);
    value.completed = json['completed'] as bool? ?? false;
    value.deleted = json['deleted'] as bool? ?? false;
    value.deletedAt = date(json['deletedAt']);
    value.createdAt = date(json['createdAt']) ?? DateTime.now();
    value.updatedAt = date(json['updatedAt']) ?? value.createdAt;
    value.completedAt = date(json['completedAt']);
    value.dueDatesJson = json['dueDatesJson'] as String?;
    value.pendingGroupSyncId = json['pendingGroupSyncId'] as String?;
    value.rolledOverFrom = json['rolledOverFrom'] as String?;
    return value;
  }

  static Map<String, dynamic> taskGroupToJson(TaskGroup value) => {
    'id': value.id,
    'syncId': value.syncId,
    'name': value.name,
    'sortOrder': value.sortOrder,
    'colorTag': value.colorTag,
    'createdAt': value.createdAt.toIso8601String(),
    'updatedAt': value.updatedAt.toIso8601String(),
  };

  static TaskGroup taskGroupFromJson(Map<String, dynamic> json) {
    final value = TaskGroup(
      name: json['name'] as String? ?? '',
      sortOrder: json['sortOrder'] as int? ?? 0,
      colorTag: json['colorTag'] as int? ?? 0,
    );
    value.id = json['id'] as int? ?? 0;
    _restoreSyncId(value, json);
    value.createdAt = date(json['createdAt']) ?? value.createdAt;
    value.updatedAt = date(json['updatedAt']) ?? value.updatedAt;
    return value;
  }

  static Map<String, dynamic> noteToJson(NoteCollection value) => {
    'id': value.id,
    'syncId': value.syncId,
    'title': value.title,
    'content': value.content,
    'groupId': value.groupId,
    'pendingGroupSyncId': value.pendingGroupSyncId,
    'pinned': value.pinned,
    'colorTag': value.colorTag,
    'deleted': value.deleted,
    'useCount': value.useCount,
    'lastUsedAt': value.lastUsedAt?.toIso8601String(),
    'sortOrder': value.sortOrder,
    'createdAt': value.createdAt.toIso8601String(),
    'updatedAt': value.updatedAt.toIso8601String(),
  };

  static NoteCollection noteFromJson(Map<String, dynamic> json) {
    final value = NoteCollection(
      title: json['title'] as String? ?? '',
      content: json['content'] as String? ?? '',
      groupId: json['groupId'] as int?,
      pinned: json['pinned'] as bool? ?? false,
      colorTag: json['colorTag'] as int? ?? 0,
      sortOrder: json['sortOrder'] as int? ?? 0,
    );
    value.id = json['id'] as int? ?? 0;
    _restoreSyncId(value, json);
    value.deleted = json['deleted'] as bool? ?? false;
    value.useCount = json['useCount'] as int? ?? 0;
    value.lastUsedAt = date(json['lastUsedAt']);
    value.pendingGroupSyncId = json['pendingGroupSyncId'] as String?;
    value.createdAt = date(json['createdAt']) ?? DateTime.now();
    value.updatedAt = date(json['updatedAt']) ?? value.createdAt;
    return value;
  }

  static Map<String, dynamic> noteGroupToJson(NoteGroup value) => {
    'id': value.id,
    'syncId': value.syncId,
    'name': value.name,
    'sortOrder': value.sortOrder,
    'colorTag': value.colorTag,
    'createdAt': value.createdAt.toIso8601String(),
    'updatedAt': value.updatedAt.toIso8601String(),
  };

  static NoteGroup noteGroupFromJson(Map<String, dynamic> json) {
    final value = NoteGroup(
      name: json['name'] as String? ?? '',
      sortOrder: json['sortOrder'] as int? ?? 0,
      colorTag: json['colorTag'] as int? ?? 0,
    );
    value.id = json['id'] as int? ?? 0;
    _restoreSyncId(value, json);
    value.createdAt = date(json['createdAt']) ?? value.createdAt;
    value.updatedAt = date(json['updatedAt']) ?? value.updatedAt;
    return value;
  }

  static Map<String, dynamic> usageToJson(AppUsageRecord value) => {
    'id': value.id,
    'dateKey': value.dateKey,
    'processName': value.processName,
    'appName': value.appName,
    'exePath': value.exePath,
    'durationSeconds': value.durationSeconds,
    'lastActiveAt': value.lastActiveAt?.toIso8601String(),
  };

  static AppUsageRecord usageFromJson(Map<String, dynamic> json) {
    final value = AppUsageRecord(
      dateKey: json['dateKey'] as String? ?? '',
      processName: json['processName'] as String? ?? '',
      appName: json['appName'] as String? ?? '',
      exePath: json['exePath'] as String? ?? '',
      durationSeconds: json['durationSeconds'] as int? ?? 0,
      lastActiveAt: date(json['lastActiveAt']),
    );
    value.id = json['id'] as int? ?? 0;
    return value;
  }

  static Map<String, dynamic> tombstoneToJson(SyncTombstone value) => {
    'syncId': value.syncId,
    'entityType': value.entityType,
    'legacyKey': value.legacyKey,
    'deletedAt': value.deletedAt.toIso8601String(),
  };

  static SyncTombstone tombstoneFromJson(Map<String, dynamic> json) {
    return SyncTombstone(
      syncId: json['syncId'] as String? ?? '',
      entityType: json['entityType'] as String? ?? '',
      legacyKey: json['legacyKey'] as String?,
      deletedAt: date(json['deletedAt']) ?? DateTime.now().toUtc(),
    );
  }

  static DateTime? date(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value as String);
  }

  static void _restoreSyncId(dynamic value, Map<String, dynamic> json) {
    final syncId = json['syncId'] as String? ?? '';
    if (syncId.isNotEmpty) value.syncId = syncId;
  }
}
