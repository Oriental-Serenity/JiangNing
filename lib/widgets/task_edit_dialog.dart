import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:lunar/lunar.dart';

import '../../theme/app_theme.dart';
import '../../theme/app_colors.dart';
import '../../models/task_collection.dart';
import '../../models/task_group.dart';
import '../../services/task_service.dart';

/// 新建/编辑任务对话框（左右结构：左标题备注，右日历+设置项）
class TaskEditDialog extends StatefulWidget {
  final TaskCollection? task;

  const TaskEditDialog({super.key, this.task});

  @override
  State<TaskEditDialog> createState() => _TaskEditDialogState();
}

class _TaskEditDialogState extends State<TaskEditDialog> {
  late TextEditingController _titleCtrl;
  late TextEditingController _noteCtrl;

  DateTime? _dueDate;
  int _repeatType = 0;
  int? _groupId;
  int? _selectedQuickIdx;
  bool _isLunar = false;
  bool _multiMode = false;
  late bool _completed;
  final Set<DateTime> _multiSelected = {};
  late TextEditingController _intervalCtrl;

  late DateTime _focusedDay;
  DateTime? _selectedDay;

  static const _weekNames = ['日', '一', '二', '三', '四', '五', '六'];
  static const _monthNames = [
    '1月',
    '2月',
    '3月',
    '4月',
    '5月',
    '6月',
    '7月',
    '8月',
    '9月',
    '10月',
    '11月',
    '12月',
  ];

  static const _repeatLabels = {
    0: '不重复',
    1: '每天',
    6: '工作日',
    7: '周末',
    8: '法定工作日',
    9: '法定节假日',
    2: '每周',
    3: '每月',
    4: '每年',
    5: '每N天',
  };

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    _titleCtrl = TextEditingController(text: t?.title ?? '');
    _noteCtrl = TextEditingController(text: t?.note ?? '');
    _repeatType = t?.repeatType ?? 0;
    _groupId = t?.groupId;
    _isLunar = t?.isLunar ?? false;
    _completed = t?.completed ?? false;
    _intervalCtrl = TextEditingController(
      text: (t?.repeatInterval ?? 3).toString(),
    );

    if (t != null) {
      _dueDate = t.dueDate;
      _selectedDay = t.dueDate;
      _focusedDay = t.dueDate ?? today;
      _selectedQuickIdx = null;
      // 加载多日任务
      if (t.dueDatesJson != null) {
        try {
          final list = jsonDecode(t.dueDatesJson!) as List;
          _multiSelected.addAll(list.map((s) => DateTime.parse(s as String)));
          if (_multiSelected.isNotEmpty) {
            _multiMode = true;
            _selectedDay = _multiSelected.first;
          }
        } catch (_) {}
      }
    } else {
      _dueDate = today;
      _selectedDay = today;
      _focusedDay = today;
      _selectedQuickIdx = 0;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    _intervalCtrl.dispose();
    super.dispose();
  }

  (String, int) _lunarInfo(DateTime day) {
    try {
      final solar = Solar.fromYmd(day.year, day.month, day.day);
      final lunar = Lunar.fromSolar(solar);
      final sf = solar.getFestivals();
      if (sf.isNotEmpty) {
        return (sf.first.length > 3 ? sf.first.substring(0, 3) : sf.first, 1);
      }
      final lf = lunar.getFestivals();
      if (lf.isNotEmpty) {
        return (lf.first.length > 3 ? lf.first.substring(0, 3) : lf.first, 1);
      }
      final jq = lunar.getJieQi();
      if (jq.isNotEmpty) return (jq, 2);
      final d = lunar.getDayInChinese();
      if (d == '初一') return (lunar.getMonthInChinese(), 0);
      return (d, 0);
    } catch (_) {
      return ('', 0);
    }
  }

  String _formatDue() {
    if (_dueDate == null) return '无';
    final d = _dueDate!;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(d.year, d.month, d.day);
    final diff = due.difference(today).inDays;
    String base;
    // 农历模式：显示节日或农历日
    if (_isLunar) {
      final solar = Solar.fromYmd(d.year, d.month, d.day);
      final lunar = Lunar.fromSolar(solar);
      final festivals = lunar.getFestivals();
      final lunarLabel = festivals.isNotEmpty
          ? festivals.first
          : '农历${lunar.getDayInChinese()}';
      if (diff == 0) {
        base = '今天($lunarLabel)';
      } else if (diff == 1)
        base = '明天($lunarLabel)';
      else
        base = lunarLabel;
    } else {
      if (diff == 0) {
        base = '今天';
      } else if (diff == 1)
        base = '明天';
      else
        base = '${d.month}月${d.day}日';
    }
    if (d.hour != 0 || d.minute != 0) {
      base +=
          ' ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    }
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.sizeOf(context).width < 640;
    // Android 窄屏：全屏弹窗（接近笔记编辑样式）
    if (isNarrow && Theme.of(context).platform == TargetPlatform.android) {
      final mq = MediaQuery.sizeOf(context);
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Material(
            color: AppColors.cardBg,
            child: SizedBox(
              width: mq.width - 16,
              height: mq.height * 0.92,
              child: Column(
            children: [
              // 顶部：关闭 + 标题 + 保存
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: '关闭',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, color: Color(0xFF9AA0B0)),
                    ),
                    Expanded(
                      child: Text(
                        widget.task == null ? '新建任务' : '编辑任务',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: _onSave,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4A6CF7),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          '保存',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (widget.task != null) ...[
                      GestureDetector(
                        onTap: () async {
                          final t = widget.task;
                          if (t == null) return;
                          // 走 toggle：自动处理重复任务滚到下一条
                          await TaskService.instance.toggle(t.id);
                          if (mounted) {
                            setState(() => _completed = !_completed);
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 24, height: 24,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: _completed ? const Color(0xFF4A6CF7) : Colors.transparent,
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: _completed ? const Color(0xFF4A6CF7) : const Color(0xFFC8CCD6),
                              width: 2,
                            ),
                          ),
                          child: _completed
                              ? const Icon(Icons.check, size: 16, color: Colors.white)
                              : null,
                        ),
                      ),
                    ],
                    Expanded(
                      child: TextField(
                        controller: _titleCtrl,
                        autofocus: true,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _onSave(),
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          decoration: _completed ? TextDecoration.lineThrough : null,
                          decorationColor: AppColors.textHint,
                        ),
                        decoration: InputDecoration(
                          hintText: '待办标题',
                          hintStyle: TextStyle(color: AppColors.textHint),
                          filled: true,
                          fillColor: AppColors.inputBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: TextField(
                  controller: _noteCtrl,
                  minLines: 2,
                  maxLines: 6,
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: '备注（可选）',
                    hintStyle: TextStyle(color: AppColors.textHint),
                    filled: true,
                    fillColor: AppColors.inputBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ),
              // 中部可滚动：快捷日期 + 重复 + 日历
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _mobileSectionLabel('快捷日期'),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          _quickChip('昨天', _selectedQuickIdx == -1, () => _setQuickDate(-1, -1)),
                          _quickChip('今天', _selectedQuickIdx == 0, () => _setQuickDate(0, 0)),
                          _quickChip('明天', _selectedQuickIdx == 1, () => _setQuickDate(1, 1)),
                          _quickChip('下周', _selectedQuickIdx == 2, () => _setQuickDate(2, 7)),
                          _quickChip('无日期', _dueDate == null && !_multiMode, _clearDueDate),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _mobileSectionLabel('重复'),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final entry in _repeatLabels.entries)
                            _quickChip(entry.value, _repeatType == entry.key, () => setState(() => _repeatType = entry.key)),
                        ],
                      ),
                      if (_repeatType == 5) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            SizedBox(
                              width: 72,
                              child: TextField(
                                controller: _intervalCtrl,
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                decoration: InputDecoration(
                                  isDense: true,
                                  filled: true,
                                  fillColor: AppColors.cardBg,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('天重复一次', style: TextStyle(color: AppColors.textSecondary)),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      _buildRightColumn(),
                    ],
                  ),
                ),
              ),
              // 底部固定：时间
              Container(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
                child: _buildSettingRow(
                  Icons.access_time,
                  '时间',
                  _multiMode ? '已选 ${_multiSelected.length} 天' : _formatDue(),
                  _multiMode ? _showMultiDatesSheet : _showTimePicker,
                ),
              ),
            ],
          ),
        ),
        ),
        ),
    );
    }
    // 宽屏（桌面）：居中弹窗，左右分栏
    return Dialog(
      backgroundColor: AppColors.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: isNarrow
          ? const EdgeInsets.all(12)
          : const EdgeInsets.symmetric(horizontal: 40),
      child: SizedBox(
        width: isNarrow ? double.infinity : 720,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppTheme.accentBlue.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.add_task,
                        size: 18,
                        color: AppTheme.accentBlue,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      widget.task == null ? '新建任务' : '编辑任务',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // 左右两栏：窄屏上下排列，宽屏左右分栏
                if (isNarrow)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLeftColumn(),
                      const SizedBox(height: 20),
                      _buildRightColumn(),
                    ],
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _buildLeftColumn()),
                      const SizedBox(width: 20),
                      _buildRightColumn(),
                    ],
                  ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text('取消', style: TextStyle(color: AppColors.textSecondary)),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _onSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('保存'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _mobileSectionLabel(String label) => Text(
    label,
    style: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: AppColors.textSecondary,
    ),
  );

  /// 左栏：标题 + 备注 + 快捷日期 + 重复设置
  Widget _buildLeftColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (widget.task != null) ...[
              GestureDetector(
                onTap: () async {
                  final t = widget.task;
                  if (t == null) return;
                  await TaskService.instance.toggle(t.id);
                  if (mounted) {
                    setState(() => _completed = !_completed);
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 26, height: 26,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    color: _completed ? const Color(0xFF4A6CF7) : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _completed ? const Color(0xFF4A6CF7) : const Color(0xFFC8CCD6),
                      width: 2,
                    ),
                  ),
                  child: _completed
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : null,
                ),
              ),
            ],
            Expanded(
              child: TextField(
                controller: _titleCtrl,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _onSave(),
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  decoration: _completed ? TextDecoration.lineThrough : null,
                  decorationColor: AppColors.textHint,
                ),
                decoration: InputDecoration(
                  hintText: '任务标题',
                  hintStyle: TextStyle(color: AppColors.textHint),
                  filled: true,
                  fillColor: AppColors.inputBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _noteCtrl,
          maxLines: 8,
          minLines: 3,
          style: TextStyle(color: AppColors.textPrimary, fontSize: 13),
          decoration: InputDecoration(
            hintText: '备注（可选）',
            hintStyle: TextStyle(color: AppColors.textHint),
            filled: true,
            fillColor: AppColors.inputBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
        ),
        const SizedBox(height: 8),
        // 快捷日期
        Text(
          '快捷',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _quickChip('今天', _selectedQuickIdx == 0, () => _setQuickDate(0, 0)),
            _quickChip('明天', _selectedQuickIdx == 1, () => _setQuickDate(1, 1)),
            _quickChip('下周', _selectedQuickIdx == 2, () => _setQuickDate(2, 7)),
            _quickChip(
              '下月',
              _selectedQuickIdx == 3,
              () => _setQuickDate(3, 30),
            ),
            _quickChip('无日期', _dueDate == null && !_multiMode, _clearDueDate),
          ],
        ),
        const SizedBox(height: 10),
        // 重复设置直接铺开
        Text(
          '重复',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ..._repeatLabels.entries.map((e) {
              final selected = _repeatType == e.key;
              return GestureDetector(
                onTap: () => setState(() => _repeatType = e.key),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? AppTheme.accentBlue : AppColors.inputBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    e.value,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? Colors.white : AppColors.textSecondary,
                    ),
                  ),
                ),
              );
            }),
            if (_repeatType == 5) ...[
              SizedBox(
                width: 44,
                child: TextField(
                  controller: _intervalCtrl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                  ),
                ),
              ),
              Text(
                '天重复1次',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ],
        ),
      ],
    );
  }

  /// 右栏：日历 + 设置项
  Widget _buildRightColumn() {
    final isNarrow = MediaQuery.sizeOf(context).width < 640;
    final groups = TaskService.instance.groups;
    return SizedBox(
      width: isNarrow ? double.infinity : 320,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 切换chips行
          Row(
            children: [
              _segmentedControl(
                options: ['阳历', '农历'],
                selectedIndex: _isLunar ? 1 : 0,
                onChanged: (i) => setState(() => _isLunar = i == 1),
              ),
              const Spacer(),
              _segmentedControl(
                options: ['单日', '多日'],
                selectedIndex: _multiMode ? 1 : 0,
                onChanged: (i) {
                  setState(() {
                    _multiMode = i == 1;
                    if (_multiMode &&
                        _multiSelected.isEmpty &&
                        _selectedDay != null) {
                      _multiSelected.add(_selectedDay!);
                    }
                    if (!_multiMode) {
                      _multiSelected.clear();
                      // 同步单日日期
                      if (_selectedDay != null) {
                        final h = _dueDate?.hour ?? 0;
                        final m = _dueDate?.minute ?? 0;
                        _dueDate = DateTime(
                          _selectedDay!.year,
                          _selectedDay!.month,
                          _selectedDay!.day,
                          h,
                          m,
                        );
                      }
                    }
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AppColors.inputBg,
              borderRadius: BorderRadius.circular(16),
            ),
            padding: EdgeInsets.all(isNarrow ? 5 : 8),
            child: TableCalendar(
              firstDay: DateTime(2020),
              lastDay: DateTime(2035),
              focusedDay: _focusedDay,
              selectedDayPredicate: (day) {
                if (_multiMode) {
                  return _multiSelected.any((d) => isSameDay(d, day));
                }
                return isSameDay(_selectedDay, day);
              },
              calendarFormat: CalendarFormat.month,
              availableCalendarFormats: const {CalendarFormat.month: '月'},
              daysOfWeekHeight: isNarrow ? 18 : 22,
              rowHeight: isNarrow ? 56 : 50,
              headerStyle: HeaderStyle(
                formatButtonVisible: false,
                titleCentered: true,
                leftChevronIcon: Icon(
                  Icons.chevron_left,
                  color: AppColors.textSecondary,
                  size: isNarrow ? 18 : 20,
                ),
                rightChevronIcon: Icon(
                  Icons.chevron_right,
                  color: AppColors.textSecondary,
                  size: isNarrow ? 18 : 20,
                ),
                headerPadding: const EdgeInsets.symmetric(vertical: 2),
              ),
              calendarBuilders: CalendarBuilders(
                headerTitleBuilder: (context, day) => Text(
                  '${day.year}年${_monthNames[day.month - 1]}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                dowBuilder: (context, day) => Center(
                  child: Text(
                    _weekNames[day.weekday % 7],
                    style: TextStyle(fontSize: 11, color: AppColors.textHint),
                  ),
                ),
                defaultBuilder: (context, day, _) =>
                    _miniCell(day, false, _isDaySelected(day)),
                todayBuilder: (context, day, _) =>
                    _miniCell(day, true, _isDaySelected(day)),
                selectedBuilder: (context, day, _) =>
                    _miniCell(day, false, true),
              ),
              onDaySelected: (selected, focused) {
                setState(() {
                  _focusedDay = focused;
                  if (_multiMode) {
                    _selectedDay = selected;
                    final existing = _multiSelected.firstWhere(
                      (d) => isSameDay(d, selected),
                      orElse: () => DateTime(1970),
                    );
                    if (existing.year == 1970) {
                      _multiSelected.add(selected);
                    } else {
                      _multiSelected.remove(existing);
                    }
                  } else {
                    _selectedQuickIdx = null;
                    _selectedDay = selected;
                    if (_dueDate != null) {
                      _dueDate = DateTime(
                        selected.year,
                        selected.month,
                        selected.day,
                        _dueDate!.hour,
                        _dueDate!.minute,
                      );
                    } else {
                      _dueDate = selected;
                    }
                  }
                });
              },
              onPageChanged: (f) => _focusedDay = f,
            ),
          ),
          if (_multiMode) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  '已选 ${_multiSelected.length} 天',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => setState(() => _multiSelected.clear()),
                  child: Text(
                    '清空',
                    style: TextStyle(fontSize: 11, color: Colors.red),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          if (groups.isNotEmpty)
            _buildSettingRow(
              Icons.folder,
              '分组',
              _groupId == null ? '未分组' : _selectedGroupName(groups),
              () => _showGroupSheet(groups),
            ),
        ],
      ),
    );
  }

  bool _isDaySelected(DateTime day) {
    if (_multiMode) return _multiSelected.any((d) => isSameDay(d, day));
    return _selectedDay != null && isSameDay(_selectedDay!, day);
  }

  Widget _miniCell(DateTime day, bool isToday, bool isSelected) {
    final (sub, type) = _lunarInfo(day);
    final mainText = _isLunar
        ? (sub.isEmpty ? '${day.day}' : sub)
        : '${day.day}';
    final subText = _isLunar ? '${day.day}' : sub;
    return Container(
      margin: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        color: isSelected
            ? AppTheme.accentBlue
            : (isToday
                  ? AppTheme.accentBlue.withValues(alpha: 0.12)
                  : Colors.transparent),
        shape: BoxShape.circle,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            mainText,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected || isToday
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: isSelected
                  ? Colors.white
                  : (isToday ? AppTheme.accentBlue : AppColors.textPrimary),
            ),
          ),
          Text(
            subText,
            style: TextStyle(
              fontSize: 8,
              color: isSelected
                  ? Colors.white70
                  : (type == 1
                        ? Colors.red
                        : (type == 2
                              ? const Color(0xFF4CAF50)
                              : AppColors.textHint)),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _segmentedControl({
    required List<String> options,
    required int selectedIndex,
    required ValueChanged<int> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.inputBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(options.length, (i) {
          final selected = i == selectedIndex;
          return GestureDetector(
            onTap: () => onChanged(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? AppColors.cardBg : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 3,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                options[i],
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _quickChip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppTheme.accentBlue : AppColors.inputBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  void _setQuickDate(int idx, int offset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = idx == 3
        ? _sameDayNextMonth(today)
        : today.add(Duration(days: offset));
    setState(() {
      _selectedQuickIdx = idx;
      _dueDate = target;
      _selectedDay = _dueDate;
      _focusedDay = _dueDate!;
      if (_multiMode) {
        _multiSelected
          ..clear()
          ..add(_dueDate!);
      }
    });
  }

  DateTime _sameDayNextMonth(DateTime date) {
    final nextMonth = DateTime(date.year, date.month + 1);
    final lastDay = DateTime(nextMonth.year, nextMonth.month + 1, 0).day;
    return DateTime(
      nextMonth.year,
      nextMonth.month,
      date.day.clamp(1, lastDay),
    );
  }

  String _selectedGroupName(List<TaskGroup> groups) {
    for (final group in groups) {
      if (group.id == _groupId) return group.name;
    }
    return '未分组';
  }

  void _clearDueDate() {
    setState(() {
      _selectedQuickIdx = null;
      _dueDate = null;
      _selectedDay = null;
      _multiMode = false;
      _multiSelected.clear();
    });
  }

  Widget _buildSettingRow(
    IconData icon,
    String label,
    String value,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const Spacer(),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: AppColors.textHint),
          ],
        ),
      ),
    );
  }

  void _showMultiDatesSheet() {
    final sorted = _multiSelected.toList()..sort((a, b) => a.compareTo(b));
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: AppColors.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              ...sorted.map(
                (d) => ListTile(
                  leading: const Icon(
                    Icons.calendar_today,
                    size: 20,
                    color: AppTheme.accentBlue,
                  ),
                  title: Text(
                    '${d.month}月${d.day}日',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.close, size: 18, color: Colors.red),
                    onPressed: () {
                      setState(
                        () =>
                            _multiSelected.removeWhere((x) => isSameDay(x, d)),
                      );
                      Navigator.of(ctx).pop();
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  void _onSave() {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    final dates = _multiMode
        ? (_multiSelected.toList()..sort((a, b) => a.compareTo(b)))
        : <DateTime>[];
    Navigator.of(context).pop({
      'title': title,
      'note': _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      'dueDate': (_multiMode && dates.isNotEmpty) ? dates.first : _dueDate,
      'multiDatesJson': (_multiMode && _multiSelected.isNotEmpty)
          ? (() {
              final l = _multiSelected.toList()..sort((a, b) => a.compareTo(b));
              return jsonEncode(l.map((d) => d.toIso8601String()).toList());
            })()
          : null,
      'repeatType': _repeatType,
      'repeatInterval': _repeatType == 5
          ? (int.tryParse(_intervalCtrl.text) ?? 1).clamp(1, 3650)
          : null,
      'groupId': _groupId,
      'isLunar': _isLunar,
      'completed': _completed,
    });
  }

  void _showTimePicker() async {
    final initial = TimeOfDay.fromDateTime(_dueDate ?? DateTime.now());
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: '选择时间',
    );
    if (picked != null && _dueDate != null) {
      setState(() {
        _dueDate = DateTime(
          _dueDate!.year,
          _dueDate!.month,
          _dueDate!.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  void _showGroupSheet(List<TaskGroup> groups) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: AppColors.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(
                  Icons.folder_off,
                  size: 20,
                  color: _groupId == null
                      ? AppTheme.accentBlue
                      : AppColors.textHint,
                ),
                title: Text(
                  '未分组',
                  style: TextStyle(
                    color: _groupId == null
                        ? AppTheme.accentBlue
                        : AppColors.textPrimary,
                    fontWeight: _groupId == null
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
                onTap: () {
                  setState(() => _groupId = null);
                  Navigator.of(ctx).pop();
                },
              ),
              ...groups.map(
                (g) => ListTile(
                  leading: Icon(
                    Icons.folder,
                    size: 20,
                    color: _groupId == g.id
                        ? AppTheme.accentBlue
                        : AppColors.textHint,
                  ),
                  title: Text(
                    g.name,
                    style: TextStyle(
                      color: _groupId == g.id
                          ? AppTheme.accentBlue
                          : AppColors.textPrimary,
                      fontWeight: _groupId == g.id
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                  onTap: () {
                    setState(() => _groupId = g.id);
                    Navigator.of(ctx).pop();
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
