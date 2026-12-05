import 'sync_identity.dart';

/// 待办任务（JSON 本地存储模型）
class TaskCollection {
  /// 本地自增主键（仅 UI 列表键与分组外键使用；跨设备同步以 [syncId] 为准）
  int id = 0;

  late String syncId;

  late DateTime updatedAt;

  /// 任务标题
  late String title;

  /// 备注
  String? note;

  /// 是否已完成
  bool completed = false;

  /// 已删除任务保留本体，避免旧快照在同步竞态中将其重新插入。
  bool deleted = false;

  DateTime? deletedAt;

  /// 创建时间
  late DateTime createdAt;

  /// 完成时间
  DateTime? completedAt;

  /// 截止日期（当天 0 点）
  DateTime? dueDate;

  /// 重复类型：0=无 1=每天 2=每周 3=每月 4=每年 5=自定义间隔
  int repeatType = 0;

  /// 自定义重复间隔（天）
  int? repeatInterval;

  /// 月/年重复的原始日期，避免 31 日经过短月后漂移。
  int? repeatAnchorDay;

  /// 所属分组 ID（null = 未分组）
  int? groupId;

  /// 远程同步时引用的分组 syncId；分组尚未同步到本地时暂存于此，分组到达后回填 groupId。
  String? pendingGroupSyncId;

  /// 是否农历日期
  bool isLunar = false;

  /// 提醒时间
  DateTime? reminderAt;

  /// 多选日期序列（JSON 数组字符串，存 DateTime.toIso8601String）
  String? dueDatesJson;

  /// 排序序号
  int sortOrder = 0;

  /// 循环任务自动滚到下一条时，记录上一条的 syncId。
  /// 用于用户撤销完成时反向回收未被编辑过的子任务。
  String? rolledOverFrom;

  TaskCollection({
    required this.title,
    this.note,
    this.dueDate,
    this.repeatType = 0,
    this.repeatInterval,
    this.repeatAnchorDay,
    this.groupId,
    this.isLunar = false,
    this.reminderAt,
    this.sortOrder = 0,
  }) {
    final now = DateTime.now();
    syncId = SyncIdentity.create();
    createdAt = now;
    updatedAt = now;
  }
}
