import 'sync_identity.dart';

/// 笔记（JSON 本地存储模型）
class NoteCollection {
  /// 本地自增主键（仅 UI 列表键与分组外键使用；跨设备同步以 [syncId] 为准）
  int id = 0;

  late String syncId;

  /// 笔记标题
  late String title;

  /// 笔记内容
  late String content;

  /// 所属分组 ID（null = 未分类）
  int? groupId;

  /// 远程同步时引用的分组 syncId；分组尚未同步到本地时暂存于此，分组到达后回填 groupId。
  String? pendingGroupSyncId;

  /// 是否置顶
  bool pinned = false;

  /// 颜色标签（0-5）
  int colorTag = 0;

  /// 是否删除（软删除，回收站）
  bool deleted = false;

  /// 使用次数（enter 上屏/复制时累加）
  int useCount = 0;

  /// 最近使用时间
  DateTime? lastUsedAt;

  /// 分组内排序序号（用于拖动排序）
  int sortOrder = 0;

  late DateTime createdAt;
  late DateTime updatedAt;

  NoteCollection({
    required this.title,
    required this.content,
    this.groupId,
    this.pinned = false,
    this.colorTag = 0,
    this.sortOrder = 0,
  }) {
    final now = DateTime.now();
    syncId = SyncIdentity.create();
    createdAt = now;
    updatedAt = now;
  }

  /// 显示用标题：有标题用标题，无标题取内容前20字
  String get displayTitle {
    if (title.isNotEmpty) return title;
    return content.length > 20 ? '${content.substring(0, 20)}…' : content;
  }
}
