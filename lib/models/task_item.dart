/// 待办任务模型
class TaskItem {
  /// 唯一标识
  final String id;

  /// 任务标题
  final String title;

  /// 创建时间（毫秒时间戳）
  final int createdAt;

  /// 完成时间（毫秒时间戳，未完成则为 null）
  final int? completedAt;

  /// 是否已完成
  final bool completed;

  /// 备注
  final String? note;

  const TaskItem({
    required this.id,
    required this.title,
    required this.createdAt,
    this.completedAt,
    this.completed = false,
    this.note,
  });

  /// 创建新任务
  factory TaskItem.create(String title, {String? note}) {
    return TaskItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      note: note,
    );
  }

  TaskItem copyWith({
    String? title,
    bool? completed,
    int? completedAt,
    String? note,
  }) {
    return TaskItem(
      id: id,
      title: title ?? this.title,
      createdAt: createdAt,
      completedAt: completedAt ??
          (completed == true
              ? DateTime.now().millisecondsSinceEpoch
              : (completed == false ? null : this.completedAt)),
      completed: completed ?? this.completed,
      note: note ?? this.note,
    );
  }

  /// 智能日期显示：今天 / 昨天 / MM-dd
  String get displayDate {
    final now = DateTime.now();
    final date = DateTime.fromMillisecondsSinceEpoch(createdAt);
    final today = DateTime(now.year, now.month, now.day);
    final taskDay = DateTime(date.year, date.month, date.day);
    final diff = today.difference(taskDay).inDays;

    if (diff == 0) return '今天';
    if (diff == 1) return '昨天';
    if (diff == 2) return '前天';
    return '${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt,
        'completedAt': completedAt,
        'completed': completed,
        'note': note,
      };

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
        id: json['id'] as String,
        title: json['title'] as String,
        createdAt: json['createdAt'] as int,
        completedAt: json['completedAt'] as int?,
        completed: json['completed'] as bool? ?? false,
        note: json['note'] as String?,
      );
}
