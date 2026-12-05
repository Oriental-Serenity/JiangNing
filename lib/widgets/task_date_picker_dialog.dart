import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:lunar/lunar.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_colors.dart';

/// 中文日历选择对话框（含农历/节日/节气，支持阳历农历切换、单日/多选）
class TaskDatePickerDialog extends StatefulWidget {
  final DateTime initialDate;

  const TaskDatePickerDialog({super.key, required this.initialDate});

  @override
  State<TaskDatePickerDialog> createState() => _TaskDatePickerDialogState();
}

class _TaskDatePickerDialogState extends State<TaskDatePickerDialog> {
  late DateTime _focusedDay;
  DateTime? _singleSelected; // 单选模式选中
  final Set<DateTime> _multiSelected = {}; // 多选模式选中
  bool _lunarPrimary = false;
  bool _multiMode = false; // false=单选 true=多选

  static const _monthNames = [
    '1月', '2月', '3月', '4月', '5月', '6月',
    '7月', '8月', '9月', '10月', '11月', '12月',
  ];

  static const _weekNames = ['日', '一', '二', '三', '四', '五', '六'];

  @override
  void initState() {
    super.initState();
    _focusedDay = widget.initialDate;
    _singleSelected = widget.initialDate;
  }

  (String, int) _lunarInfo(DateTime day) {
    try {
      final solar = Solar.fromYmd(day.year, day.month, day.day);
      final lunar = Lunar.fromSolar(solar);

      final solarFestivals = solar.getFestivals();
      if (solarFestivals.isNotEmpty) {
        final n = solarFestivals.first;
        return (n.length > 3 ? n.substring(0, 3) : n, 1);
      }

      final lunarFestivals = lunar.getFestivals();
      if (lunarFestivals.isNotEmpty) {
        final n = lunarFestivals.first;
        return (n.length > 3 ? n.substring(0, 3) : n, 1);
      }

      final jieQi = lunar.getJieQi();
      if (jieQi.isNotEmpty) return (jieQi, 2);

      final dayInChinese = lunar.getDayInChinese();
      if (dayInChinese == '初一') return (lunar.getMonthInChinese(), 0);
      return (dayInChinese, 0);
    } catch (_) {
      return ('', 0);
    }
  }

  Color _subColor(int type, bool isSelected) {
    if (isSelected) return Colors.white70;
    if (type == 1) return Colors.red;
    if (type == 2) return const Color(0xFF4CAF50);
    return AppColors.textHint;
  }

  bool get _isTodaySelected {
    final today = DateTime.now();
    if (_multiMode) {
      return _multiSelected.any((d) => isSameDay(d, today));
    }
    return _singleSelected != null && isSameDay(_singleSelected!, today);
  }

  bool _isDateSelected(DateTime day) {
    if (_multiMode) {
      return _multiSelected.any((d) => isSameDay(d, day));
    }
    return _singleSelected != null && isSameDay(_singleSelected!, day);
  }

  void _jumpToToday() {
    setState(() {
      _focusedDay = DateTime.now();
      if (!_multiMode) _singleSelected = DateTime.now();
    });
  }

  void _onDaySelected(DateTime day) {
    setState(() {
      if (_multiMode) {
        // 多选：切换
        final existing = _multiSelected.firstWhere(
          (d) => isSameDay(d, day),
          orElse: () => DateTime(1970),
        );
        if (existing.year == 1970) {
          _multiSelected.add(day);
        } else {
          _multiSelected.remove(existing);
        }
      } else {
        _singleSelected = day;
      }
    });
  }

  List<DateTime> _getResult() {
    if (_multiMode) {
      return _multiSelected.toList()..sort((a, b) => a.compareTo(b));
    }
    return [_singleSelected!];
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isNarrow = size.width < 600;
    return Dialog(
      backgroundColor: AppColors.cardBg,
      insetPadding: EdgeInsets.symmetric(horizontal: isNarrow ? 12 : 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 第一行：标题 + 关闭
            Row(
              children: [
                Text('选择日期',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                const Spacer(),
                if (!_isTodaySelected)
                  GestureDetector(
                    onTap: _jumpToToday,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppTheme.accentBlue,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        '今天',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(Icons.close, size: 20, color: AppColors.textSecondary),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            // 第二行：单日/多选 + 阳历/农历 切换
            Row(
              children: [
                _segment(children: [
                  _switchChip('单日', !_multiMode, () => setState(() => _multiMode = false)),
                  _switchChip('多选', _multiMode, () => setState(() => _multiMode = true)),
                ]),
                const SizedBox(width: 8),
                _segment(children: [
                  _switchChip('阳历', !_lunarPrimary, () => setState(() => _lunarPrimary = false)),
                  _switchChip('农历', _lunarPrimary, () => setState(() => _lunarPrimary = true)),
                ]),
                const Spacer(),
              ],
            ),
            const SizedBox(height: 8),
            // 日历
            TableCalendar(
              firstDay: DateTime(2020),
              lastDay: DateTime(2035),
              focusedDay: _focusedDay,
              selectedDayPredicate: (day) => _isDateSelected(day),
              calendarFormat: CalendarFormat.month,
              availableCalendarFormats: const {CalendarFormat.month: '月'},
              daysOfWeekHeight: 24,
              rowHeight: 76,
              headerStyle: HeaderStyle(
                formatButtonVisible: false,
                titleCentered: true,
                leftChevronIcon: Icon(Icons.chevron_left, color: AppColors.textSecondary, size: 22),
                rightChevronIcon: Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 22),
                headerPadding: const EdgeInsets.symmetric(vertical: 4),
              ),
              calendarBuilders: CalendarBuilders(
                headerTitleBuilder: (context, day) {
                  return Text(
                    '${day.year}年${_monthNames[day.month - 1]}',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  );
                },
                dowBuilder: (context, day) {
                  return Center(
                    child: Text(
                      _weekNames[day.weekday % 7],
                      style: TextStyle(fontSize: 12, color: AppColors.textHint),
                    ),
                  );
                },
                defaultBuilder: (context, day, focusedDay) {
                  return _buildCell(day, isToday: false, isSelected: _isDateSelected(day));
                },
                todayBuilder: (context, day, focusedDay) {
                  return _buildCell(day, isToday: true, isSelected: _isDateSelected(day));
                },
                outsideBuilder: (context, day, focusedDay) {
                  return _buildCell(day, isToday: false, isSelected: false, isOutside: true);
                },
              ),
              onDaySelected: (selectedDay, focusedDay) {
                _onDaySelected(selectedDay);
                _focusedDay = focusedDay;
              },
              onPageChanged: (focusedDay) {
                _focusedDay = focusedDay;
              },
            ),
            // 多选时显示已选数量
            if (_multiMode) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Text('已选 ${_multiSelected.length} 天',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  const Spacer(),
                  if (_multiSelected.isNotEmpty)
                    GestureDetector(
                      onTap: () => setState(() => _multiSelected.clear()),
                      child: Text('清空', style: TextStyle(fontSize: 12, color: Colors.red)),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            // 按钮
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('取消', style: TextStyle(color: AppColors.textSecondary)),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(_getResult()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  ),
                  child: const Text('确定', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _segment({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.inputBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }

  Widget _switchChip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppTheme.accentBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildCell(DateTime day, {required bool isToday, required bool isSelected, bool isOutside = false}) {
    final (sub, type) = _lunarInfo(day);

    final String mainText;
    final String subText;
    if (_lunarPrimary) {
      mainText = sub.isEmpty ? '${day.day}' : sub;
      subText = '${day.day}';
    } else {
      mainText = '${day.day}';
      subText = sub;
    }

    final mainColor = isSelected
        ? Colors.white
        : isOutside
            ? AppColors.textHint.withValues(alpha: 0.3)
            : isToday
                ? AppTheme.accentBlue
                : AppColors.textPrimary;

    final subColor = isSelected
        ? Colors.white70
        : isOutside
            ? AppColors.textHint.withValues(alpha: 0.25)
            : _subColor(type, false);

    return Container(
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: isSelected
            ? AppTheme.accentBlue
            : isToday
                ? AppTheme.accentBlue.withValues(alpha: 0.12)
                : Colors.transparent,
        shape: isToday || isSelected ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isToday || isSelected ? null : BorderRadius.circular(10),
        border: (isToday && !isSelected) ? Border.all(color: AppTheme.accentBlue, width: 1.2) : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            mainText,
            style: TextStyle(
              fontSize: 16,
              fontWeight: isSelected || isToday ? FontWeight.w700 : FontWeight.w500,
              color: mainColor,
            ),
          ),
          if (subText.isNotEmpty)
            Text(
              subText,
              style: TextStyle(fontSize: 11, color: subColor),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}
