import 'sync_identity.dart';

/// 待办任务分组
class TaskGroup {
  /// 本地自增主键
  int id = 0;

  late String syncId;

  /// 分组名称
  late String name;

  /// 排序序号（越小越靠前）
  late int sortOrder;

  /// 分组颜色标签（0-5）
  int colorTag = 0;

  late DateTime createdAt;
  late DateTime updatedAt;

  TaskGroup({required this.name, this.sortOrder = 0, this.colorTag = 0}) {
    final now = DateTime.now();
    syncId = SyncIdentity.create();
    createdAt = now;
    updatedAt = now;
  }
}
