import 'package:lunar/lunar.dart';

import '../models/task_collection.dart';

class RepeatType {
  static const int none = 0;
  static const int daily = 1;
  static const int weekly = 2;
  static const int monthly = 3;
  static const int yearly = 4;
  static const int custom = 5;
  static const int workday = 6;
  static const int weekend = 7;
  static const int statutoryWorkday = 8;
  static const int statutoryHoliday = 9;
}

class TaskRecurrence {
  const TaskRecurrence._();

  static DateTime? nextDueDate(TaskCollection task) {
    final base = task.dueDate ?? DateTime.now();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime? candidate;
    switch (task.repeatType) {
      case RepeatType.daily:
        candidate = base.add(const Duration(days: 1));
      case RepeatType.weekly:
        candidate = base.add(const Duration(days: 7));
      case RepeatType.monthly:
        candidate = _sameDayInMonth(base, base.year, base.month + 1,
            task.repeatAnchorDay ?? base.day);
      case RepeatType.yearly:
        candidate = _sameDayInMonth(base, base.year + 1, base.month,
            task.repeatAnchorDay ?? base.day);
      case RepeatType.custom:
        final interval = (task.repeatInterval ?? 1).clamp(1, 3650);
        candidate = base.add(Duration(days: interval));
      case RepeatType.workday:
        candidate = _nextMatchingDay(base, (date) => date.weekday <= 5);
      case RepeatType.weekend:
        candidate = _nextMatchingDay(base, (date) => date.weekday >= 6);
      case RepeatType.statutoryWorkday:
        candidate = _nextMatchingDay(base, _isStatutoryWorkday);
      case RepeatType.statutoryHoliday:
        candidate = _nextMatchingDay(base, (date) {
          final holiday = HolidayUtil.getHolidayByYmd(
            date.year,
            date.month,
            date.day,
          );
          return holiday != null && !holiday.isWork();
        });
      default:
        return null;
    }
    if (candidate == null) return null;
    // 补签：如果下一次已经是过去，继续往前推到下一个未来的匹配日
    // （覆盖多天没打开 app、今天才补完成的场景）
    return _advanceToFuture(task, candidate, today);
  }

  static DateTime _advanceToFuture(TaskCollection task, DateTime from, DateTime today) {
    var next = from;
    var guard = 0;
    while (next.isBefore(today) && guard < 3660) {
      next = _step(task, next);
      guard++;
    }
    return next;
  }

  static DateTime _step(TaskCollection task, DateTime from) {
    switch (task.repeatType) {
      case RepeatType.daily:
        return from.add(const Duration(days: 1));
      case RepeatType.weekly:
        return from.add(const Duration(days: 7));
      case RepeatType.monthly:
        return _sameDayInMonth(from, from.year, from.month + 1,
            task.repeatAnchorDay ?? from.day);
      case RepeatType.yearly:
        return _sameDayInMonth(from, from.year + 1, from.month,
            task.repeatAnchorDay ?? from.day);
      case RepeatType.custom:
        final interval = (task.repeatInterval ?? 1).clamp(1, 3650);
        return from.add(Duration(days: interval));
      case RepeatType.workday:
        return _nextMatchingDay(from, (d) => d.weekday <= 5) ?? from.add(const Duration(days: 1));
      case RepeatType.weekend:
        return _nextMatchingDay(from, (d) => d.weekday >= 6) ?? from.add(const Duration(days: 1));
      case RepeatType.statutoryWorkday:
        return _nextMatchingDay(from, _isStatutoryWorkday) ?? from.add(const Duration(days: 1));
      case RepeatType.statutoryHoliday:
        return _nextMatchingDay(from, (d) {
          final h = HolidayUtil.getHolidayByYmd(d.year, d.month, d.day);
          return h != null && !h.isWork();
        }) ?? from.add(const Duration(days: 1));
      default:
        return from.add(const Duration(days: 1));
    }
  }

  static DateTime _sameDayInMonth(DateTime base, int year, int month, int day) {
    final normalized = DateTime(year, month);
    final lastDay = DateTime(normalized.year, normalized.month + 1, 0).day;
    return DateTime(
      normalized.year,
      normalized.month,
      day.clamp(1, lastDay),
      base.hour,
      base.minute,
      base.second,
    );
  }

  static DateTime? _nextMatchingDay(
    DateTime base,
    bool Function(DateTime date) matches,
  ) {
    var next = DateTime(
      base.year,
      base.month,
      base.day + 1,
      base.hour,
      base.minute,
      base.second,
    );
    for (var i = 0; i < 3700; i++) {
      if (matches(next)) return next;
      next = next.add(const Duration(days: 1));
    }
    return null;
  }

  static bool _isStatutoryWorkday(DateTime date) {
    final holiday = HolidayUtil.getHolidayByYmd(
      date.year,
      date.month,
      date.day,
    );
    return holiday?.isWork() ?? date.weekday <= 5;
  }
}
