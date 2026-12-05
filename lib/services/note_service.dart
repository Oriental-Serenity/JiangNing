import 'package:flutter/material.dart';

import '../models/note_collection.dart';
import '../models/note_group.dart';
import '../models/sync_tombstone.dart';
import 'backup_entity_codec.dart';
import 'json_repo.dart';
import 'sync_metadata.dart';

/// 笔记排序模式
enum NoteSortMode {
  frequency, // 高频使用（默认）
  manual, // 手动拖动排序
  updated, // 更新时间
  created, // 创建时间
}

/// 笔记服务 - JSON 本地存储，支持分组/排序/高频统计
class NoteService extends ChangeNotifier {
  NoteService._();
  static final NoteService instance = NoteService._();

  JsonRepo get _repo => JsonRepo.instance;

  /// 通知监听者刷新（数据被外部导入/清除后调用）
  void refresh() => notifyListeners();

  // === 搜索关键词 ===
  String _searchKeyword = '';
  String get searchKeyword => _searchKeyword;

  // === 当前选中分组（null = 全部，-1 = 未分类） ===
  int? _selectedGroupId;
  int? get selectedGroupId => _selectedGroupId;

  // === 排序模式 ===
  NoteSortMode _sortMode = NoteSortMode.frequency;
  NoteSortMode get sortMode => _sortMode;

  // ==================== 笔记查询 ====================

  /// 所有未删除笔记（按当前排序模式 + 分组过滤）
  List<NoteCollection> get notes {
    Iterable<NoteCollection> query = _repo.notes.where((n) => !n.deleted);
    final gid = _selectedGroupId;
    if (gid != null) {
      query = query.where((n) =>
          gid == -1 ? n.groupId == null : n.groupId == gid);
    }

    final list = query.toList();
    _sortNotes(list);

    if (_searchKeyword.isEmpty) return list;
    final kw = _searchKeyword.toLowerCase();
    return list
        .where((n) => n.displayTitle.toLowerCase().contains(kw))
        .toList();
  }

  /// 回收站笔记
  List<NoteCollection> get trashed => _repo.notes
      .where((n) => n.deleted)
      .toList()
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  int get totalCount => _repo.notes.where((n) => !n.deleted).length;
  int get pinnedCount =>
      _repo.notes.where((n) => !n.deleted && n.pinned).length;

  /// 未分类笔记数（groupId 为 null）
  int get uncategorizedCount =>
      _repo.notes.where((n) => !n.deleted && n.groupId == null).length;

  NoteCollection? noteById(int id) {
    for (final n in _repo.notes) {
      if (n.id == id) return n;
    }
    return null;
  }

  /// 按排序模式排序
  void _sortNotes(List<NoteCollection> list) {
    switch (_sortMode) {
      case NoteSortMode.frequency:
        list.sort((a, b) {
          if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
          if (a.useCount != b.useCount) return b.useCount.compareTo(a.useCount);
          final aUsed = a.lastUsedAt;
          final bUsed = b.lastUsedAt;
          if (aUsed != null && bUsed != null) return bUsed.compareTo(aUsed);
          if (aUsed != null) return -1;
          if (bUsed != null) return 1;
          return b.updatedAt.compareTo(a.updatedAt);
        });
        break;
      case NoteSortMode.manual:
        list.sort((a, b) {
          if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
          if (a.sortOrder != b.sortOrder) {
            return a.sortOrder.compareTo(b.sortOrder);
          }
          return b.updatedAt.compareTo(a.updatedAt);
        });
        break;
      case NoteSortMode.updated:
        list.sort((a, b) {
          if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
          return b.updatedAt.compareTo(a.updatedAt);
        });
        break;
      case NoteSortMode.created:
        list.sort((a, b) {
          if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
          return b.createdAt.compareTo(a.createdAt);
        });
        break;
    }
  }

  // ==================== 笔记 CRUD ====================

  Future<NoteCollection> add(
    String title, {
    String content = '',
    int? groupId,
    int? colorTag,
  }) async {
    final note = NoteCollection(
      title: title.trim(),
      content: content.trim(),
      groupId: groupId,
    );
    if (colorTag != null) note.colorTag = colorTag.clamp(0, 5);
    // 新笔记 sortOrder 设为最大，排在最后
    var maxOrder = 0;
    for (final n in _repo.notes) {
      if (n.deleted) continue;
      if (groupId != null && n.groupId != groupId) continue;
      if (n.sortOrder > maxOrder) maxOrder = n.sortOrder;
    }
    note.sortOrder = maxOrder + 1;

    _repo.assignNoteId(note);
    _repo.notes.add(note);
    await _repo.persistNotes();
    notifyListeners();
    return note;
  }

  Future<void> updateNote(
    int id, {
    String? title,
    String? content,
    int? groupId,
  }) async {
    final note = noteById(id);
    if (note == null) return;
    if (title != null) note.title = title.trim();
    if (content != null) note.content = content.trim();
    if (groupId != null) note.groupId = groupId;
    note.updatedAt = DateTime.now();
    await _repo.persistNotes();
    notifyListeners();
  }

  /// 兼容旧接口
  Future<void> updateContent(int id, String content) async =>
      updateNote(id, content: content);

  /// 软删除
  Future<void> softDelete(int id) async {
    final note = noteById(id);
    if (note == null) return;
    note.deleted = true;
    note.updatedAt = DateTime.now().toUtc();
    _addNoteTombstone(note);
    await _repo.persistNotes();
    await _repo.persistTombstones();
    notifyListeners();
  }

  /// 永久删除
  Future<void> permanentDelete(int id) async {
    final note = noteById(id);
    if (note == null) return;
    _repo.tombstones.add(
      SyncMetadata.tombstone(
        note.syncId,
        SyncEntityType.note,
        legacyKey: SyncMetadata.noteLegacyKey(note),
      ),
    );
    _repo.notes.removeWhere((n) => n.id == id);
    await _repo.persistNotes();
    await _repo.persistTombstones();
    notifyListeners();
  }

  /// 从回收站恢复
  Future<void> restore(int id) async {
    final note = noteById(id);
    if (note == null) return;
    note.deleted = false;
    _repo.tombstones.removeWhere((tb) =>
        tb.entityType == SyncEntityType.note && tb.syncId == note.syncId);
    note.updatedAt = DateTime.now().toUtc();
    await _repo.persistNotes();
    await _repo.persistTombstones();
    notifyListeners();
  }

  /// 清空回收站
  Future<void> clearTrash() async {
    final trashed = _repo.notes.where((n) => n.deleted).toList();
    if (trashed.isEmpty) return;
    for (final note in trashed) {
      _repo.tombstones.add(
        SyncMetadata.tombstone(
          note.syncId,
          SyncEntityType.note,
          legacyKey: SyncMetadata.noteLegacyKey(note),
        ),
      );
    }
    _repo.notes.removeWhere((n) => n.deleted);
    await _repo.persistNotes();
    await _repo.persistTombstones();
    notifyListeners();
  }

  /// 批量软删除
  Future<void> batchSoftDelete(List<int> ids) async {
    if (ids.isEmpty) return;
    final idSet = ids.toSet();
    var changed = false;
    for (final note in _repo.notes) {
      if (idSet.contains(note.id)) {
        note.deleted = true;
        note.updatedAt = DateTime.now().toUtc();
        _addNoteTombstone(note);
        changed = true;
      }
    }
    if (changed) {
      await _repo.persistNotes();
      await _repo.persistTombstones();
      notifyListeners();
    }
  }

  void _addNoteTombstone(NoteCollection note) {
    final exists = _repo.tombstones.any(
      (tb) => tb.entityType == SyncEntityType.note && tb.syncId == note.syncId,
    );
    if (!exists) {
      _repo.tombstones.add(SyncMetadata.tombstone(
        note.syncId,
        SyncEntityType.note,
        legacyKey: SyncMetadata.noteLegacyKey(note),
      ));
    }
  }

  /// 批量移动分组
  Future<void> batchMoveToGroup(List<int> ids, int? groupId) async {
    if (ids.isEmpty) return;
    final idSet = ids.toSet();
    for (final note in _repo.notes) {
      if (idSet.contains(note.id)) {
        note.groupId = groupId;
        note.updatedAt = DateTime.now();
      }
    }
    await _repo.persistNotes();
    notifyListeners();
  }

  /// 批量改颜色
  Future<void> batchSetColor(List<int> ids, int colorTag) async {
    if (ids.isEmpty) return;
    final tag = colorTag.clamp(0, 5);
    final idSet = ids.toSet();
    for (final note in _repo.notes) {
      if (idSet.contains(note.id)) {
        note.colorTag = tag;
        note.updatedAt = DateTime.now();
      }
    }
    await _repo.persistNotes();
    notifyListeners();
  }

  Future<void> togglePin(int id) async {
    final note = noteById(id);
    if (note == null) return;
    note.pinned = !note.pinned;
    note.updatedAt = DateTime.now();
    await _repo.persistNotes();
    notifyListeners();
  }

  Future<void> setColor(int id, int colorTag) async {
    final note = noteById(id);
    if (note == null) return;
    note.colorTag = colorTag.clamp(0, 5);
    note.updatedAt = DateTime.now();
    await _repo.persistNotes();
    notifyListeners();
  }

  /// 记录使用（enter上屏/复制时调用）
  Future<void> recordUse(int id) async {
    final note = noteById(id);
    if (note == null) return;
    note.useCount++;
    note.lastUsedAt = DateTime.now();
    note.updatedAt = DateTime.now();
    await _repo.persistNotes();
    notifyListeners();
  }

  /// 移动笔记到指定分组
  Future<void> moveToGroup(int id, int? groupId) async {
    final note = noteById(id);
    if (note == null) return;
    note.groupId = groupId;
    note.updatedAt = DateTime.now();
    await _repo.persistNotes();
    notifyListeners();
  }

  /// 重新排序（拖动排序后调用，传入新顺序的 id 列表）
  Future<void> reorder(List<int> orderedIds) async {
    final orderById = <int, int>{
      for (var i = 0; i < orderedIds.length; i++) orderedIds[i]: i,
    };
    var changed = false;
    for (final note in _repo.notes) {
      final order = orderById[note.id];
      if (order != null) {
        note.sortOrder = order;
        note.updatedAt = DateTime.now();
        changed = true;
      }
    }
    if (changed) {
      await _repo.persistNotes();
      notifyListeners();
    }
  }

  // ==================== 分组管理 ====================

  List<NoteGroup> get groups => _repo.noteGroups.toList()
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  NoteGroup? groupById(int id) {
    for (final g in _repo.noteGroups) {
      if (g.id == id) return g;
    }
    return null;
  }

  Future<NoteGroup> addGroup(String name, {int colorTag = 0}) async {
    var maxOrder = 0;
    for (final g in _repo.noteGroups) {
      if (g.sortOrder > maxOrder) maxOrder = g.sortOrder;
    }
    final group = NoteGroup(name: name.trim(), colorTag: colorTag)
      ..sortOrder = maxOrder + 1;
    _repo.assignNoteGroupId(group);
    _repo.noteGroups.add(group);
    await _repo.persistNoteGroups();
    notifyListeners();
    return group;
  }

  Future<void> updateGroup(int id, {String? name, int? colorTag}) async {
    final group = groupById(id);
    if (group == null) return;
    if (name != null) group.name = name.trim();
    if (colorTag != null) group.colorTag = colorTag;
    group.updatedAt = DateTime.now();
    await _repo.persistNoteGroups();
    notifyListeners();
  }

  Future<void> deleteGroup(int id) async {
    final group = groupById(id);
    if (group == null) return;
    // 删除分组时，该分组下的笔记移到未分类
    for (final note in _repo.notes) {
      if (note.groupId == id) {
        note.groupId = null;
        note.updatedAt = DateTime.now();
      }
    }
    _repo.tombstones.add(
      SyncMetadata.tombstone(
        group.syncId,
        SyncEntityType.noteGroup,
        legacyKey: SyncMetadata.groupLegacyKey(group.name),
      ),
    );
    _repo.noteGroups.removeWhere((g) => g.id == id);
    await _repo.persistNotes();
    await _repo.persistNoteGroups();
    await _repo.persistTombstones();
    if (_selectedGroupId == id) _selectedGroupId = null;
    notifyListeners();
  }

  /// 分组重新排序
  Future<void> reorderGroups(List<int> orderedIds) async {
    final orderById = <int, int>{
      for (var i = 0; i < orderedIds.length; i++) orderedIds[i]: i,
    };
    for (final group in _repo.noteGroups) {
      final order = orderById[group.id];
      if (order != null) {
        group.sortOrder = order;
        group.updatedAt = DateTime.now();
      }
    }
    await _repo.persistNoteGroups();
    notifyListeners();
  }

  void selectGroup(int? groupId) {
    _selectedGroupId = groupId;
    notifyListeners();
  }

  // ==================== 设置 ====================

  void setSearchKeyword(String keyword) {
    _searchKeyword = keyword;
    notifyListeners();
  }

  void setSortMode(NoteSortMode mode) {
    _sortMode = mode;
    notifyListeners();
  }

  // ==================== 远程增量同步（按 syncId + updatedAt LWW）====================

  NoteGroup? groupBySyncId(String syncId) {
    for (final g in _repo.noteGroups) {
      if (g.syncId == syncId) return g;
    }
    return null;
  }

  NoteCollection? noteBySyncId(String syncId) {
    for (final n in _repo.notes) {
      if (n.syncId == syncId) return n;
    }
    return null;
  }

  /// 远程分组 syncId -> 本地 id；分组尚未到达返回 null。
  int? localGroupIdFor(String? groupSyncId) {
    if (groupSyncId == null || groupSyncId.isEmpty) return null;
    return groupBySyncId(groupSyncId)?.id;
  }

  /// 本地分组 id -> 分组 syncId（推送时翻译用）。
  String? groupSyncIdOf(int? groupId) {
    if (groupId == null) return null;
    return groupById(groupId)?.syncId;
  }

  /// 远程分组 upsert（LWW）。
  Future<void> upsertRemoteGroup(Map<String, dynamic> json) async {
    final incoming = BackupEntityCodec.noteGroupFromJson(json);
    final tombstone = _repo.tombstones.where(
      (tb) => tb.entityType == SyncEntityType.noteGroup &&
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
      _repo.assignNoteGroupId(incoming);
      _repo.noteGroups.add(incoming);
    }
    await _repo.persistNoteGroups();
    // 分组刚到：把之前引用它、暂未解析的笔记回填到本地分组。
    var changed = false;
    for (final n in _repo.notes) {
      if (n.pendingGroupSyncId == incoming.syncId) {
        n.groupId = incoming.id;
        n.pendingGroupSyncId = null;
        changed = true;
      }
    }
    if (changed) await _repo.persistNotes();
  }

  /// 远程笔记 upsert（LWW）。deleted=true 时走删除。
  Future<void> upsertRemoteNote(Map<String, dynamic> json, int? localGroupId) async {
    final incoming = BackupEntityCodec.noteFromJson(json);
    final tombstone = _repo.tombstones.where(
      (tb) => tb.entityType == SyncEntityType.note &&
          tb.syncId == incoming.syncId,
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
      // 删除指令到达即删，不参与时钟比较。
      await removeRemoteNote(
        incoming.syncId,
        deletedAt: BackupEntityCodec.date(json['deletedAt']),
      );
      return;
    }
    final existing = noteBySyncId(incoming.syncId);
    if (existing != null) {
      if (!incoming.updatedAt.isAfter(existing.updatedAt)) return;
      existing
        ..title = incoming.title
        ..content = incoming.content
        ..groupId = localGroupId
        ..pendingGroupSyncId = incoming.pendingGroupSyncId
        ..pinned = incoming.pinned
        ..colorTag = incoming.colorTag
        ..deleted = incoming.deleted
        ..useCount = incoming.useCount > existing.useCount
            ? incoming.useCount
            : existing.useCount
        ..lastUsedAt = incoming.lastUsedAt
        ..sortOrder = incoming.sortOrder
        ..createdAt = incoming.createdAt
        ..updatedAt = incoming.updatedAt;
    } else {
      _repo.assignNoteId(incoming);
      _repo.notes.add(incoming);
    }
    await _repo.persistNotes();
  }

  /// 远程删除：按 syncId 永久删除笔记（同步语义）。
  Future<void> removeRemoteNote(String syncId, {DateTime? deletedAt}) async {
    final at = deletedAt ?? DateTime.now().toUtc();
    final exists = _repo.tombstones.any(
      (tb) => tb.entityType == SyncEntityType.note && tb.syncId == syncId,
    );
    if (!exists) {
      _repo.tombstones.add(SyncTombstone(
        syncId: syncId,
        entityType: SyncEntityType.note,
        deletedAt: at,
      ));
      await _repo.persistTombstones();
    }
    final note = noteBySyncId(syncId);
    if (note != null) {
      _repo.notes.removeWhere((n) => n.syncId == syncId);
      await _repo.persistNotes();
    }
  }

  /// 远程删除分组：分组下笔记移到未分类后删除。
  Future<void> removeRemoteNoteGroup(String syncId) async {
    final group = groupBySyncId(syncId);
    if (group == null) {
      if (!_repo.tombstones.any((tb) =>
          tb.entityType == SyncEntityType.noteGroup && tb.syncId == syncId)) {
        _repo.tombstones.add(SyncMetadata.tombstone(syncId, SyncEntityType.noteGroup));
        await _repo.persistTombstones();
      }
      return;
    }
    final gid = group.id;
    for (final n in _repo.notes) {
      if (n.groupId == gid) n.groupId = null;
    }
    _repo.noteGroups.removeWhere((g) => g.id == gid);
    if (!_repo.tombstones.any((tb) =>
        tb.entityType == SyncEntityType.noteGroup && tb.syncId == syncId)) {
      _repo.tombstones.add(SyncMetadata.tombstone(syncId, SyncEntityType.noteGroup));
      await _repo.persistTombstones();
    }
    await _repo.persistNotes();
    await _repo.persistNoteGroups();
  }
}
