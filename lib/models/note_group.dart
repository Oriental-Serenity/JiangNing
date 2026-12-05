import 'sync_identity.dart';

/// 笔记分组
class NoteGroup {
  /// 本地自增主键
  int id = 0;

  late String syncId;

  /// 分组名称
  late String name;

  /// 排序序号（越小越靠前，用于拖动排序）
  late int sortOrder;

  /// 分组颜色标签（0-5）
  int colorTag = 0;

  late DateTime createdAt;
  late DateTime updatedAt;

  NoteGroup({required this.name, this.sortOrder = 0, this.colorTag = 0}) {
    final now = DateTime.now();
    syncId = SyncIdentity.create();
    createdAt = now;
    updatedAt = now;
  }
}
