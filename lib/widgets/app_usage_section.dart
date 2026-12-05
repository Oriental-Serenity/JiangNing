import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../models/app_usage_item.dart';
import '../services/app_usage_service.dart';
import 'app_usage_icon.dart';

/// 应用使用记录界面（日 / 周 / 月 统计）
class AppUsageSection extends StatefulWidget {
  const AppUsageSection({super.key});

  @override
  State<AppUsageSection> createState() => _AppUsageSectionState();
}

/// 应用列表排序方式
enum _SortMode {
  durationDesc,
  durationAsc,
  nameAsc,
  nameDesc,
}

extension on _SortMode {
  String get label {
    switch (this) {
      case _SortMode.durationDesc:
        return '时长 ↓';
      case _SortMode.durationAsc:
        return '时长 ↑';
      case _SortMode.nameAsc:
        return '名称 A-Z';
      case _SortMode.nameDesc:
        return '名称 Z-A';
    }
  }
}

class _AppUsageSectionState extends State<AppUsageSection> {
  // 多巴胺配色池
  static const List<Color> _palette = [
    Color(0xFF4A6CF7),
    Color(0xFFFF6B6B),
    Color(0xFF4ECDC4),
    Color(0xFFFFD93D),
    Color(0xFF9B59B6),
    Color(0xFF2ECC71),
    Color(0xFFFF9F43),
    Color(0xFFFF6B9D),
    Color(0xFF00B894),
    Color(0xFF6C5CE7),
  ];

  /// 当前排序方式
  _SortMode _sortMode = _SortMode.durationDesc;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppUsageService.instance,
      builder: (context, _) {
        final service = AppUsageService.instance;
        final ranked = service.currentRanked;

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              _buildDurationCard(service),
              const SizedBox(height: 14),
              _buildAppListCard(service, ranked),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  // ==================== 日 / 周 / 月 分段切换 ====================

  Widget _buildRangeSwitcher(AppUsageService service) {
    Widget segment(UsageRange r, String label) {
      final active = service.range == r;
      return GestureDetector(
        onTap: () => service.setRange(r),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: active ? AppColors.cardBg : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: active
                ? [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 3,
                        offset: const Offset(0, 1))
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.inputBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          segment(UsageRange.day, '日'),
          segment(UsageRange.week, '周'),
          segment(UsageRange.month, '月'),
        ],
      ),
    );
  }

  // ==================== 时长大卡片 ====================

  Widget _buildDurationCard(AppUsageService service) {
    final total = service.currentTotalSeconds;
    final isDay = service.range == UsageRange.day;

    // 对比文字
    String subText;
    if (isDay) {
      final y = service.yesterdayTotalSeconds;
      if (y > 0) {
        final diff = total - y;
        final abs = diff.abs();
        subText = diff <= 0
            ? '较昨日减少 ${_formatDuration(abs)}'
            : '较昨日增加 ${_formatDuration(abs)}';
      } else {
        subText = '昨日无记录';
      }
    } else {
      final days = service.activeDaysInRange;
      final avg = days > 0 ? (total / days).round() : 0;
      subText = '近$days天 · 日均 ${_formatDuration(avg)}';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.chevron_left, size: 16, color: AppColors.textHint),
              const SizedBox(width: 4),
              Text(isDay ? '今日屏幕使用时长' : '${_rangeLabel(service.range)}使用时长',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const Spacer(),
              _buildRangeSwitcher(service),
            ],
          ),
          const SizedBox(height: 10),
          Text(_formatDuration(total),
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 4),
          Text(subText,
              style: TextStyle(fontSize: 11, color: AppColors.textHint)),
        ],
      ),
    );
  }

  String _rangeLabel(UsageRange r) {
    switch (r) {
      case UsageRange.day:
        return '今日';
      case UsageRange.week:
        return '近7天';
      case UsageRange.month:
        return '近30天';
    }
  }

  // ==================== 应用列表卡片 ====================

  Widget _buildAppListCard(AppUsageService service, List<AppUsageItem> ranked) {
    if (ranked.isEmpty) return const SizedBox.shrink();
    final total = service.currentTotalSeconds;
    final sorted = _applySort(ranked);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(service.range == UsageRange.day ? '今日应用使用情况' : '应用使用情况',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary)),
              const Spacer(),
              _buildClearButton(),
              const SizedBox(width: 8),
              PopupMenuButton<_SortMode>(
                color: AppColors.cardBg,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                offset: const Offset(0, 36),
                onSelected: (m) => setState(() => _sortMode = m),
                itemBuilder: (context) => [
                  for (final m in [
                    _SortMode.durationDesc,
                    _SortMode.durationAsc,
                    _SortMode.nameAsc,
                    _SortMode.nameDesc,
                  ])
                    PopupMenuItem<_SortMode>(
                      value: m,
                      child: Row(
                        children: [
                          Icon(
                            m == _sortMode
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            size: 16,
                            color: m == _sortMode
                                ? const Color(0xFF4A6CF7)
                                : AppColors.textHint,
                          ),
                          const SizedBox(width: 8),
                          Text(m.label,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: m == _sortMode
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: m == _sortMode
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary)),
                        ],
                      ),
                    ),
                ],
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.inputBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sort, size: 14, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Text(_sortMode.label,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ..._buildAppGrid(sorted, total),
        ],
      ),
    );
  }

  // ==================== 清除记录（二次确认） ====================

  Widget _buildClearButton() {
    return GestureDetector(
      onTap: _confirmClearRecords,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.inputBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_outline, size: 14, color: AppColors.textSecondary),
            const SizedBox(width: 4),
            Text('清除记录',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }

  /// 清除全部使用记录，带二次确认
  Future<void> _confirmClearRecords() async {
    // 二次确认
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('清除使用记录'),
        content: const Text('确定要清除全部使用记录吗？\n此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('取消',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('继续',
                style: TextStyle(
                    color: AppColors.danger, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await AppUsageService.instance.clearAll();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('已清除全部使用记录'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.textPrimary,
      ),
    );
  }

  List<AppUsageItem> _applySort(List<AppUsageItem> input) {
    final list = List<AppUsageItem>.from(input);
    switch (_sortMode) {
      case _SortMode.durationDesc:
        list.sort((a, b) => b.durationSeconds.compareTo(a.durationSeconds));
        break;
      case _SortMode.durationAsc:
        list.sort((a, b) => a.durationSeconds.compareTo(b.durationSeconds));
        break;
      case _SortMode.nameAsc:
        list.sort((a, b) => a.appName.toLowerCase().compareTo(b.appName.toLowerCase()));
        break;
      case _SortMode.nameDesc:
        list.sort((a, b) => b.appName.toLowerCase().compareTo(a.appName.toLowerCase()));
        break;
    }
    return list;
  }

  /// 两列网格：每行两个应用卡片
  List<Widget> _buildAppGrid(List<AppUsageItem> ranked, int total) {
    final items = ranked.length > 10 ? ranked.take(10).toList() : ranked;
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      final left = items[i];
      final right = i + 1 < items.length ? items[i + 1] : null;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildAppCell(left, total, i)),
              const SizedBox(width: 12),
              Expanded(
                child: right != null
                    ? _buildAppCell(right, total, i + 1)
                    : const SizedBox(),
              ),
            ],
          ),
        ),
      );
    }
    return rows;
  }

  Widget _buildAppCell(AppUsageItem item, int total, int index) {
    final color = _palette[index % _palette.length];
    final ratio = total > 0 ? item.durationSeconds / total : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AppUsageIcon(item: item, size: 32, radius: 7, fallbackColor: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(item.appName,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(item.formattedDuration,
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0),
            minHeight: 4,
            backgroundColor: AppColors.inputBg,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  // ==================== 通用 ====================

  String _formatDuration(int seconds) {
    if (seconds < 60) return '$seconds秒';
    final minutes = seconds ~/ 60;
    if (minutes < 60) return '$minutes分钟';
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    return mins > 0 ? '$hours小时$mins分钟' : '$hours小时';
  }
}
