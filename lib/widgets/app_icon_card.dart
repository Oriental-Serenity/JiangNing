import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_colors.dart';
import '../models/search_item.dart';
import '../services/icon_extractor.dart';
import 'highlight_text.dart';

// ==================== 单个应用图标卡片（选中时自动滚动到可见区域） ====================

class AppIconCard extends StatefulWidget {
  final SearchItem item;
  final String keyword;
  final ValueChanged<SearchItem>? onTap;
  final ValueChanged<SearchItem>? onRemoveRecent;
  final VoidCallback? onClearRecent;
  final ValueChanged<SearchItem>? onOpenFileLocation;
  final ValueChanged<SearchItem>? onCopyFilePath;
  final bool isSelected;
  final bool deferIconLoading;

  const AppIconCard({
    super.key,
    required this.item,
    this.keyword = '',
    this.onTap,
    this.onRemoveRecent,
    this.onClearRecent,
    this.onOpenFileLocation,
    this.onCopyFilePath,
    this.isSelected = false,
    this.deferIconLoading = false,
  });

  @override
  State<AppIconCard> createState() => _AppIconCardState();
}

class _AppIconCardState extends State<AppIconCard> {
  ScrollPosition? _scrollPosition;
  bool _shouldLoadNativeIcon = false;
  final _tooltipKey = GlobalKey<TooltipState>();
  Timer? _tooltipHideTimer;

  @override
  void initState() {
    super.initState();
    _shouldLoadNativeIcon = !widget.deferIconLoading;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextPosition = Scrollable.maybeOf(context)?.position;
    if (_scrollPosition == nextPosition) return;
    _scrollPosition?.removeListener(_loadIconWhenVisible);
    _scrollPosition = nextPosition;
    if (widget.deferIconLoading && !_shouldLoadNativeIcon) {
      _scrollPosition?.addListener(_loadIconWhenVisible);
    }
    _scheduleVisibleIconCheck();
  }

  @override
  void didUpdateWidget(AppIconCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.deferIconLoading && !_shouldLoadNativeIcon) {
      _shouldLoadNativeIcon = true;
    } else if (widget.item.id != oldWidget.item.id) {
      _shouldLoadNativeIcon = !widget.deferIconLoading;
      if (widget.deferIconLoading) {
        _scrollPosition?.removeListener(_loadIconWhenVisible);
        _scrollPosition?.addListener(_loadIconWhenVisible);
      }
      _scheduleVisibleIconCheck();
    }
    // 选中状态从 false 变为 true 时，自动滚动到可见区域并弹出完整名称浮窗
    if (widget.isSelected && !oldWidget.isSelected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Scrollable.ensureVisible(
            context,
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            alignment: 0.5,
          );
          if (_hasOverflow()) {
            _tooltipKey.currentState?.ensureTooltipVisible();
            _tooltipHideTimer?.cancel();
            _tooltipHideTimer = Timer(const Duration(milliseconds: 2500), () {
              if (mounted) Tooltip.dismissAllToolTips();
            });
          }
        }
      });
    }
    // 失去选中时立即隐藏浮窗
    if (!widget.isSelected && oldWidget.isSelected) {
      _tooltipHideTimer?.cancel();
      Tooltip.dismissAllToolTips();
    }
  }

  @override
  void dispose() {
    _tooltipHideTimer?.cancel();
    _scrollPosition?.removeListener(_loadIconWhenVisible);
    super.dispose();
  }

  void _scheduleVisibleIconCheck() {
    if (_shouldLoadNativeIcon || !widget.deferIconLoading) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadIconWhenVisible());
  }

  void _loadIconWhenVisible() {
    if (!mounted || _shouldLoadNativeIcon || !widget.deferIconLoading) return;
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;

    final top = renderBox.localToGlobal(Offset.zero).dy;
    final bottom = top + renderBox.size.height;
    final screenHeight = MediaQuery.sizeOf(context).height;
    const preloadExtent = 120.0;
    if (bottom < -preloadExtent || top > screenHeight + preloadExtent) return;

    _scrollPosition?.removeListener(_loadIconWhenVisible);
    setState(() => _shouldLoadNativeIcon = true);
  }

  /// 检测标题文字在卡片宽度内是否会被截断（2 行后仍溢出）
  bool _hasOverflow() {
    const textStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w500);
    final painter = TextPainter(
      text: TextSpan(text: widget.item.title, style: textStyle),
      textDirection: TextDirection.ltr,
      maxLines: 2,
    )..layout(maxWidth: 76);
    return painter.didExceedMaxLines;
  }

  @override
  Widget build(BuildContext context) {
    final tooltipMessage =
        widget.item.subtitle.isNotEmpty &&
            widget.item.subtitle != widget.item.title
        ? '${widget.item.title}\n${widget.item.subtitle}'
        : widget.item.title;

    final card = GestureDetector(
      onTap: () => widget.onTap?.call(widget.item),
      onSecondaryTapDown: (details) =>
          _showRemoveMenu(context, details.globalPosition),
      child: AnimatedScale(
        scale: widget.isSelected ? 1.06 : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          width: 76,
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: widget.isSelected
                ? AppColors.appItemSelectedBg
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ItemIcon(
                item: widget.item,
                size: 40,
                radius: 5,
                loadNativeIcon: _shouldLoadNativeIcon,
              ),
              const SizedBox(height: 8),
              HighlightText(
                text: widget.item.title,
                keyword: widget.keyword,
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
    );

    // 只有文字被截断时才包 Tooltip
    if (!_hasOverflow()) return card;

    return Tooltip(
      key: _tooltipKey,
      message: tooltipMessage,
      waitDuration: const Duration(milliseconds: 300),
      verticalOffset: 20,
      child: card,
    );
  }

  /// 右键应用卡片：操作菜单（在鼠标点击位置弹出）
  void _showRemoveMenu(BuildContext context, Offset globalPosition) {
    if (widget.onRemoveRecent == null &&
        widget.onClearRecent == null &&
        widget.onOpenFileLocation == null &&
        widget.onCopyFilePath == null) {
      return;
    }

    final position = RelativeRect.fromLTRB(
      globalPosition.dx,
      globalPosition.dy,
      globalPosition.dx,
      globalPosition.dy,
    );

    final items = <PopupMenuEntry>[
      if (widget.onOpenFileLocation != null)
        _buildMenuItem(
          icon: Icons.folder_open,
          iconColor: AppTheme.accentBlue,
          label: '打开文件位置',
          onTap: () => widget.onOpenFileLocation?.call(widget.item),
        ),
      if (widget.onCopyFilePath != null)
        _buildMenuItem(
          icon: Icons.copy,
          iconColor: const Color(0xFF2ECC71),
          label: '复制文件路径',
          onTap: () => widget.onCopyFilePath?.call(widget.item),
        ),
      if (widget.onRemoveRecent != null || widget.onClearRecent != null)
        const PopupMenuDivider(height: 1),
      if (widget.onRemoveRecent != null)
        _buildMenuItem(
          icon: Icons.close,
          iconColor: const Color(0xFFFF8C42),
          label: '删除',
          onTap: () => widget.onRemoveRecent?.call(widget.item),
        ),
      if (widget.onClearRecent != null)
        _buildMenuItem(
          icon: Icons.delete_sweep,
          iconColor: const Color(0xFFEF476F),
          label: '删除全部',
          onTap: () => widget.onClearRecent?.call(),
        ),
    ];

    showMenu(
      context: context,
      position: position,
      color: AppColors.cardBg,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      items: items,
    );
  }

  /// 构建美化的菜单项
  PopupMenuItem _buildMenuItem({
    required IconData icon,
    required Color iconColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return PopupMenuItem(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== 图标组件（应用真实图标 / 分类默认图标） ====================

class ItemIcon extends StatelessWidget {
  final SearchItem item;
  final double size;
  final double radius;
  final bool loadNativeIcon;

  const ItemIcon({
    super.key,
    required this.item,
    this.size = 40,
    this.radius = 5,
    this.loadNativeIcon = true,
  });

  @override
  Widget build(BuildContext context) {
    if (item.metadata?['isImage'] == true && item.target != null) {
      return _buildImageThumbnail(item.target!);
    }
    final iconPath =
        item.iconPath ??
        (item.category == SearchCategory.app ? item.lnkPath : null);
    // 应用和系统入口优先加载 Windows 原生图标。
    if (loadNativeIcon && iconPath != null && iconPath.isNotEmpty) {
      return FutureBuilder<ui.Image?>(
        future: IconExtractor.instance.getIcon(iconPath),
        builder: (context, snapshot) {
          if (snapshot.hasData && snapshot.data != null) {
            return SizedBox.square(
              dimension: size,
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: RawImage(
                    image: snapshot.data,
                    width: size,
                    height: size,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            );
          }
          return _defaultIcon();
        },
      );
    }
    return _defaultIcon();
  }

  Widget _buildImageThumbnail(String path) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.file(
        File(path),
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * 2).round(),
        errorBuilder: (_, _, _) => _defaultIcon(),
      ),
    );
  }

  Widget _defaultIcon() {
    final iconBackground = item.category == SearchCategory.folder
        ? const Color(0xFFFFB347)
        : item.iconBg ?? AppTheme.accentBlue;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: iconBackground,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: item.category == SearchCategory.setting
          ? Padding(
              padding: EdgeInsets.all(size * 0.22),
              child: Image.asset(
                'assets/icons/settings-fill.png',
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
            )
          : Icon(
              item.icon ?? _categoryIcon(item.category),
              size: size * 0.55,
              color: item.iconColor,
            ),
    );
  }

  IconData _categoryIcon(SearchCategory category) {
    switch (category) {
      case SearchCategory.app:
        return Icons.apps;
      case SearchCategory.setting:
        return Icons.settings;
      case SearchCategory.folder:
        return Icons.folder;
      case SearchCategory.command:
        return Icons.terminal;
      case SearchCategory.web:
        return Icons.public;
      case SearchCategory.task:
        return Icons.add_task;
      case SearchCategory.note:
        return Icons.notes;
    }
  }
}
