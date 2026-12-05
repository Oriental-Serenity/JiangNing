import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_colors.dart';
import '../services/theme_service.dart';
import '../models/search_item.dart';
import 'app_icon_card.dart';

/// 最近使用 / 搜索结果区域
/// 默认横向滚动一行；结果超过一行容量时显示"展开"按钮，点击后多行展示
class RecentAppsSection extends StatelessWidget {
  final List<SearchItem> apps;
  final String title;
  final bool isSearchMode;
  final String keyword;
  final VoidCallback? onExpand;
  final ValueChanged<SearchItem>? onAppTap;
  final ValueChanged<SearchItem>? onRemoveRecent;
  final VoidCallback? onClearRecent;
  final ValueChanged<SearchItem>? onOpenFileLocation;
  final ValueChanged<SearchItem>? onCopyFilePath;
  final int selectedIndex;
  final bool expanded;
  final ValueChanged<bool>? onExpandedChanged;
  final int itemsPerRow;

  const RecentAppsSection({
    super.key,
    required this.apps,
    this.title = '最近使用',
    this.isSearchMode = false,
    this.keyword = '',
    this.onExpand,
    this.onAppTap,
    this.onRemoveRecent,
    this.onClearRecent,
    this.onOpenFileLocation,
    this.onCopyFilePath,
    this.selectedIndex = -1,
    this.expanded = false,
    this.onExpandedChanged,
    this.itemsPerRow = 0,
  });

  // 卡片宽度 76 + 间距 16 = 92
  static const double cardSlotWidth = 92;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeService.instance,
      builder: (context, _) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final perRow = itemsPerRow > 0
                  ? itemsPerRow
                  : (constraints.maxWidth / cardSlotWidth).floor();
              final needExpand = apps.length > perRow && perRow > 0;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTitleBar(needExpand, context),
                  const SizedBox(height: 14),
                  if (apps.isEmpty)
                    _buildEmpty()
                  else if (expanded)
                    _buildExpandedGrid()
                  else
                    _buildHorizontalGrid(),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildTitleBar(bool needExpand, BuildContext context) {
    return Row(
      children: [
        if (!isSearchMode) ...[
          GestureDetector(
            onSecondaryTap: () => _showClearAllMenu(context),
            child: Icon(
              Icons.access_time,
              size: 16,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
        ],
        GestureDetector(
          onSecondaryTap: () => _showClearAllMenu(context),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const Spacer(),
        if (needExpand && onExpandedChanged != null)
          GestureDetector(
            onTap: () => onExpandedChanged!(!expanded),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  expanded
                      ? '收起'
                      : isSearchMode
                      ? '展开${apps.length}个'
                      : '展开',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.accentBlue,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: AppTheme.accentBlue,
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// 右键标题栏：清除全部最近使用
  void _showClearAllMenu(BuildContext context) {
    if (isSearchMode || onClearRecent == null || apps.isEmpty) return;
    final renderBox = context.findRenderObject() as RenderBox?;
    final RelativeRect? position = renderBox != null
        ? (() {
            final offset = renderBox.localToGlobal(Offset.zero);
            return RelativeRect.fromLTRB(
              offset.dx,
              offset.dy,
              offset.dx + renderBox.size.width,
              offset.dy + renderBox.size.height,
            );
          })()
        : null;
    showMenu(
      context: context,
      position: position ?? const RelativeRect.fromLTRB(0, 0, 0, 0),
      color: AppColors.cardBg,
      items: [
        PopupMenuItem(
          onTap: onClearRecent,
          child: Row(
            children: [
              Icon(
                Icons.delete_sweep,
                size: 18,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 10),
              Text(
                '清除全部最近使用',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmpty() {
    return Container(
      height: 60,
      alignment: Alignment.center,
      child: Text(
        isSearchMode ? '未找到匹配结果' : '搜索并打开应用后，这里会显示最近使用',
        style: TextStyle(fontSize: 13, color: AppColors.textHint),
      ),
    );
  }

  /// 默认：横向滚动一行
  Widget _buildHorizontalGrid() {
    return SizedBox(
      height: 108,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: apps.length,
        separatorBuilder: (_, _) => const SizedBox(width: 16),
        itemBuilder: (context, index) {
          return AppIconCard(
            item: apps[index],
            keyword: keyword,
            isSelected: index == selectedIndex,
            onTap: onAppTap,
            onRemoveRecent: onRemoveRecent,
            onClearRecent: onClearRecent,
            onOpenFileLocation: onOpenFileLocation,
            onCopyFilePath: onCopyFilePath,
            deferIconLoading: expanded && isSearchMode,
          );
        },
      ),
    );
  }

  /// 展开：多行 Wrap 布局
  Widget _buildExpandedGrid() {
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      children: List.generate(apps.length, (index) {
        return AppIconCard(
          item: apps[index],
          keyword: keyword,
          isSelected: index == selectedIndex,
          onTap: onAppTap,
          onRemoveRecent: onRemoveRecent,
          onClearRecent: onClearRecent,
          onOpenFileLocation: onOpenFileLocation,
          onCopyFilePath: onCopyFilePath,
          deferIconLoading: isSearchMode,
        );
      }),
    );
  }
}
