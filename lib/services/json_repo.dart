import '../models/app_usage_record.dart';
import '../models/note_collection.dart';
import '../models/note_group.dart';
import '../models/sync_tombstone.dart';
import '../models/task_collection.dart';
import '../models/task_group.dart';
import 'backup_entity_codec.dart';
import 'json_local_store.dart';

/// 本地 JSON 仓库：启动时把全量数据读进内存，service 层直接读写内存列表，
/// 每次变更后整表序列化写回 JSON 文件（写入走临时文件替换，避免损坏）。
///
/// 取代原 Isar 数据库。跨设备同步仍以 syncId 为准；int id 仅本地自增。
class JsonRepo {
  JsonRepo._();
  static final JsonRepo instance = JsonRepo._();

  // ---- 内存中的全量数据（service 层直接引用这些列表）----
  final List<TaskCollection> tasks = [];
  final List<TaskGroup> taskGroups = [];
  final List<NoteCollection> notes = [];
  final List<NoteGroup> noteGroups = [];
  final List<AppUsageRecord> usage = [];
  final List<SyncTombstone> tombstones = [];

  // ---- 各表自增 id ----
  int _nextTaskId = 1;
  int _nextTaskGroupId = 1;
  int _nextNoteId = 1;
  int _nextNoteGroupId = 1;
  int _nextUsageId = 1;

  bool _initialized = false;
  bool get isInitialized => _initialized;

  // ---- JSON 文件名 ----
  static const _fTasks = 'task_collections.json';
  static const _fTaskGroups = 'task_groups.json';
  static const _fNotes = 'note_collections.json';
  static const _fNoteGroups = 'note_groups.json';
  static const _fUsage = 'app_usage_records.json';
  static const _fTombstones = 'sync_tombstones.json';

  Future<void> init() async {
    if (_initialized) return;
    await JsonLocalStore.instance.init();

    tasks
      ..clear()
      ..addAll(await _load(_fTasks, BackupEntityCodec.taskFromJson));
    taskGroups
      ..clear()
      ..addAll(await _load(_fTaskGroups, BackupEntityCodec.taskGroupFromJson));
    notes
      ..clear()
      ..addAll(await _load(_fNotes, BackupEntityCodec.noteFromJson));
    noteGroups
      ..clear()
      ..addAll(await _load(_fNoteGroups, BackupEntityCodec.noteGroupFromJson));
    usage
      ..clear()
      ..addAll(await _load(_fUsage, BackupEntityCodec.usageFromJson));
    tombstones
      ..clear()
      ..addAll(await _load(_fTombstones, BackupEntityCodec.tombstoneFromJson));

    _nextTaskId = _maxId(tasks) + 1;
    _nextTaskGroupId = _maxId(taskGroups) + 1;
    _nextNoteId = _maxId(notes) + 1;
    _nextNoteGroupId = _maxId(noteGroups) + 1;
    _nextUsageId = _maxId(usage) + 1;

    // 不再从旧 SharedPreferences 迁移历史数据。
    _initialized = true;
  }

  Future<List<T>> _load<T>(
    String name,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    final raw = await JsonLocalStore.instance.readCollection(name);
    return raw.map(fromJson).toList();
  }

  static int _maxId(List objects) {
    var max = 0;
    for (final o in objects) {
      final id = (o as dynamic).id as int;
      if (id > max) max = id;
    }
    return max;
  }

  /// 外部整体替换内存列表后，按现有最大 id 重置自增计数器。
  void recomputeIds() {
    _nextTaskId = _maxId(tasks) + 1;
    _nextTaskGroupId = _maxId(taskGroups) + 1;
    _nextNoteId = _maxId(notes) + 1;
    _nextNoteGroupId = _maxId(noteGroups) + 1;
    _nextUsageId = _maxId(usage) + 1;
  }

  // ---- 分配本地自增 id ----
  int assignTaskId(TaskCollection e) =>
      e.id > 0 ? e.id : (e.id = _nextTaskId++);
  int assignTaskGroupId(TaskGroup e) =>
      e.id > 0 ? e.id : (e.id = _nextTaskGroupId++);
  int assignNoteId(NoteCollection e) =>
      e.id > 0 ? e.id : (e.id = _nextNoteId++);
  int assignNoteGroupId(NoteGroup e) =>
      e.id > 0 ? e.id : (e.id = _nextNoteGroupId++);
  int assignUsageId(AppUsageRecord e) =>
      e.id > 0 ? e.id : (e.id = _nextUsageId++);

  // ---- 持久化（整表写回）----
  Future<void> persistTasks() => JsonLocalStore.instance.writeCollection(
    _fTasks,
    tasks.map(BackupEntityCodec.taskToJson).toList(),
  );
  Future<void> persistTaskGroups() => JsonLocalStore.instance.writeCollection(
    _fTaskGroups,
    taskGroups.map(BackupEntityCodec.taskGroupToJson).toList(),
  );
  Future<void> persistNotes() => JsonLocalStore.instance.writeCollection(
    _fNotes,
    notes.map(BackupEntityCodec.noteToJson).toList(),
  );
  Future<void> persistNoteGroups() => JsonLocalStore.instance.writeCollection(
    _fNoteGroups,
    noteGroups.map(BackupEntityCodec.noteGroupToJson).toList(),
  );
  Future<void> persistUsage() => JsonLocalStore.instance.writeCollection(
    _fUsage,
    usage.map(BackupEntityCodec.usageToJson).toList(),
  );
  Future<void> persistTombstones() => JsonLocalStore.instance.writeCollection(
    _fTombstones,
    tombstones.map(BackupEntityCodec.tombstoneToJson).toList(),
  );

  /// 清空全部本地数据（登出/清除数据用）。
  Future<void> clearAll() async {
    tasks.clear();
    taskGroups.clear();
    notes.clear();
    noteGroups.clear();
    usage.clear();
    tombstones.clear();
    _nextTaskId = 1;
    _nextTaskGroupId = 1;
    _nextNoteId = 1;
    _nextNoteGroupId = 1;
    _nextUsageId = 1;
    await JsonLocalStore.instance.clearAll();
  }
}
