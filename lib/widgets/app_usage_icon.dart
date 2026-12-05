import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/app_usage_item.dart';
import '../services/icon_extractor.dart';

/// 软件真实图标缩略图（加载失败时回退为首字母色块），可叠加排名角标
class AppUsageIcon extends StatelessWidget {
  final AppUsageItem item;
  final double size;
  final double radius;
  final Color fallbackColor;

  /// 排名角标（1 起），传 null 则不显示
  final int? rank;

  const AppUsageIcon({
    super.key,
    required this.item,
    required this.size,
    this.radius = 6,
    required this.fallbackColor,
    this.rank,
  });

  @override
  Widget build(BuildContext context) {
    final content = item.exePath.isNotEmpty
        ? FutureBuilder<ui.Image?>(
            future: IconExtractor.instance.getIcon(item.exePath),
            builder: (context, snapshot) {
              if (snapshot.hasData && snapshot.data != null) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: RawImage(
                    image: snapshot.data,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                  ),
                );
              }
              return _fallback();
            },
          )
        : _fallback();

    if (rank == null) return content;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          content,
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: size * 0.5,
              height: size * 0.5,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Container(
                width: size * 0.42,
                height: size * 0.42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: fallbackColor,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$rank',
                  style: TextStyle(
                    fontSize: size * 0.24,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallback() {
    final char = item.appName.isNotEmpty ? item.appName[0].toUpperCase() : '?';
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fallbackColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Text(
        char,
        style: TextStyle(
          fontSize: size * 0.45,
          fontWeight: FontWeight.w700,
          color: fallbackColor,
        ),
      ),
    );
  }
}
