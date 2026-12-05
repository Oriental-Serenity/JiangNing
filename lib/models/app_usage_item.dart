/// 应用使用记录条目
class AppUsageItem {
  /// 进程名（如 chrome.exe，小写）
  final String processName;

  /// 友好显示名称（如 Google Chrome）
  String appName;

  /// 可执行文件完整路径（用于提取软件图标，旧数据可能为空）
  String exePath;

  /// 今日使用时长（秒）
  int durationSeconds;

  /// 最后活跃时间（毫秒时间戳）
  int lastActiveAt;

  AppUsageItem({
    required this.processName,
    required this.appName,
    this.exePath = '',
    this.durationSeconds = 0,
    int? lastActiveAt,
  }) : lastActiveAt = lastActiveAt ?? DateTime.now().millisecondsSinceEpoch;

  /// 格式化时长：X小时X分 / X分X秒 / X秒
  String get formattedDuration {
    if (durationSeconds < 60) return '$durationSeconds秒';
    final minutes = durationSeconds ~/ 60;
    final seconds = durationSeconds % 60;
    if (minutes < 60) {
      return seconds > 0 ? '$minutes分$seconds秒' : '$minutes分钟';
    }
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    return mins > 0 ? '$hours小时$mins分' : '$hours小时';
  }

  /// 时长占比（0-1）
  double ratioOf(int totalSeconds) {
    if (totalSeconds <= 0) return 0;
    return durationSeconds / totalSeconds;
  }

  Map<String, dynamic> toJson() => {
        'processName': processName,
        'appName': appName,
        'exePath': exePath,
        'durationSeconds': durationSeconds,
        'lastActiveAt': lastActiveAt,
      };

  factory AppUsageItem.fromJson(Map<String, dynamic> json) => AppUsageItem(
        processName: json['processName'] as String,
        appName: json['appName'] as String? ?? json['processName'] as String,
        exePath: json['exePath'] as String? ?? '',
        durationSeconds: json['durationSeconds'] as int? ?? 0,
        lastActiveAt: json['lastActiveAt'] as int?,
      );
}
