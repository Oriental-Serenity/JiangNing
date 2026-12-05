import 'dart:math';

import 'package:flutter/material.dart';

/// 倒计时卡片顶部弧形进度条绘制
class ArcProgressPainter extends CustomPainter {
  final double progress;
  final Color color;

  ArcProgressPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.32);
    final radius = size.width * 0.40;
    final rect = Rect.fromCircle(center: center, radius: radius);

    const startAngle = 205 * pi / 180;
    const sweep = 130 * pi / 180;

    // 背景弧
    final bgPaint = Paint()
      ..color = color.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, sweep, false, bgPaint);

    // 进度弧
    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, sweep * progress.clamp(0.0, 1.0), false, fgPaint);
  }

  @override
  bool shouldRepaint(covariant ArcProgressPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
