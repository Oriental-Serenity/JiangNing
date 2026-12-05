import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// 使用时长柱状图（参考系统屏幕使用时长样式）
///
/// [values] 每根柱子的数值；[xLabels] 底部横轴标签；[yLabels] 右侧纵轴标签（自上而下）。
class UsageBarChart extends StatelessWidget {
  final List<double> values;
  final List<String> xLabels;
  final List<String> yLabels;
  final Color barColor;
  final double height;

  const UsageBarChart({
    super.key,
    required this.values,
    required this.xLabels,
    required this.yLabels,
    this.barColor = const Color(0xFF4A6CF7),
    this.height = 160,
  });

  @override
  Widget build(BuildContext context) {
    final maxV = values.isEmpty
        ? 1.0
        : values.reduce((a, b) => a > b ? a : b);
    final chartHeight = height - 28; // 底部留横轴标签空间

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: chartHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return Stack(
                      children: [
                        // 虚线网格
                        ...List.generate(yLabels.length, (i) {
                          final t = yLabels.length == 1
                              ? 0.0
                              : i / (yLabels.length - 1);
                          return Positioned(
                            left: 0,
                            right: 0,
                            bottom: t * chartHeight,
                            child: Container(
                              height: 1,
                              color: Colors.black.withValues(alpha: 0.05),
                            ),
                          );
                        }),
                        // 柱子
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: List.generate(values.length, (i) {
                            final ratio = maxV > 0 ? values[i] / maxV : 0.0;
                            return Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 2),
                                child: Container(
                                  height: ratio * chartHeight,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        barColor.withValues(alpha: 0.85),
                                        barColor.withValues(alpha: 0.55),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              // 纵轴标签
              Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: yLabels
                    .map((l) => Text(l,
                        style: TextStyle(
                            fontSize: 9, color: AppColors.textHint)))
                    .toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        // 横轴标签
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: xLabels
              .map((l) => Text(l,
                  style:
                      TextStyle(fontSize: 9, color: AppColors.textHint)))
              .toList(),
        ),
      ],
    );
  }
}
