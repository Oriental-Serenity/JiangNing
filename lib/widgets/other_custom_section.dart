import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../models/app_item.dart';

/// 其他定制 UI 区域 - 紧凑版
class OtherCustomSection extends StatelessWidget {
  final List<CustomFeatureItem> features;
  final VoidCallback? onGoSettings;
  final ValueChanged<CustomFeatureItem>? onFeatureTap;

  const OtherCustomSection({
    super.key,
    required this.features,
    this.onGoSettings,
    this.onFeatureTap,
  });

  @override
  Widget build(BuildContext context) {
    final largeItems = features.take(2).toList();
    final smallItems = features.skip(2).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          const SizedBox(height: 14),
          // 第一行：两个渐变大卡片
          if (largeItems.isNotEmpty)
            Row(
              children: [
                Expanded(
                  child: _LargeFeatureCard(
                    item: largeItems[0],
                    gradient: AppTheme.gradientBlue,
                    onTap: onFeatureTap,
                  ),
                ),
                if (largeItems.length > 1) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: _LargeFeatureCard(
                      item: largeItems[1],
                      gradient: AppTheme.gradientPurple,
                      onTap: onFeatureTap,
                    ),
                  ),
                ],
              ],
            ),
          const SizedBox(height: 10),
          // 第二行起：小卡片网格
          if (smallItems.isNotEmpty)
            Expanded(
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.6,
                ),
                itemCount: smallItems.length,
                itemBuilder: (context, index) {
                  return _SmallFeatureCard(
                    item: smallItems[index],
                    onTap: onFeatureTap,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppTheme.iconBgPurple,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(
            Icons.widgets,
            size: 18,
            color: AppTheme.accentPurple,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '其他定制 UI',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '自定义界面布局、主题、图标等，打造专属于你的工作空间。',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        GestureDetector(
          onTap: onGoSettings,
          child: const Row(
            children: [
              Text(
                '去设置',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.accentPurple,
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 16,
                color: AppTheme.accentPurple,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 渐变大卡片（前两个功能）
class _LargeFeatureCard extends StatelessWidget {
  final CustomFeatureItem item;
  final Gradient gradient;
  final ValueChanged<CustomFeatureItem>? onTap;

  const _LargeFeatureCard({
    required this.item,
    required this.gradient,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onTap?.call(item),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    item.icon,
                    size: 22,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
            // 右下角箭头按钮
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 小卡片（后四个功能）
class _SmallFeatureCard extends StatelessWidget {
  final CustomFeatureItem item;
  final ValueChanged<CustomFeatureItem>? onTap;

  const _SmallFeatureCard({
    required this.item,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onTap?.call(item),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.cardBgSoft,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: item.iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                item.icon,
                size: 18,
                color: item.iconColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              item.title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              item.subtitle,
              style: TextStyle(
                fontSize: 10,
                color: AppTheme.textHint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
