/// 同步墓碑：记录已删除实体，避免旧快照在同步竞态中把它重新插回。
class SyncTombstone {
  /// 跨设备删除标识（与实体的 syncId 对应）
  late String syncId;

  late String entityType;

  String? legacyKey;

  late DateTime deletedAt;

  SyncTombstone({
    required this.syncId,
    required this.entityType,
    required this.deletedAt,
    this.legacyKey,
  });
}
