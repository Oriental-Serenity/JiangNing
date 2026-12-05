/// 应用使用时长记录（按天按进程聚合，JSON 持久化）
///
/// 一行 = 某天某进程的当日累计时长。
/// dateKey 用 yyyy-MM-dd 字符串，字典序即时间序，便于范围查询（日/周/月）。
class AppUsageRecord {
  /// 本地自增主键
  int id = 0;

  /// 归属日期键（yyyy-MM-dd，当天 0 点）
  late String dateKey;

  /// 进程名（小写，含 .exe）
  late String processName;

  /// 友好显示名称
  String appName;

  /// exe 完整路径（提取软件图标用）
  String exePath;

  /// 当日累计使用秒数
  int durationSeconds;

  /// 最后活跃时间
  DateTime? lastActiveAt;

  AppUsageRecord({
    required this.dateKey,
    required this.processName,
    this.appName = '',
    this.exePath = '',
    this.durationSeconds = 0,
    this.lastActiveAt,
  });
}
