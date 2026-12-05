import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_colors.dart';

/// 带悬停效果的图标按钮
class HoverIconButton extends StatefulWidget {
  final IconData icon;
  final Color? color;
  final Color? hoverColor;
  final VoidCallback onTap;
  final double size;

  const HoverIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.color,
    this.hoverColor,
    this.size = 18,
  });

  @override
  State<HoverIconButton> createState() => _HoverIconButtonState();
}

class _HoverIconButtonState extends State<HoverIconButton> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final defaultColor = widget.color ?? AppColors.textSecondary;
    final hoverBg = (widget.hoverColor ?? AppTheme.accentBlue).withValues(
      alpha: 0.12,
    );
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: _hovering ? hoverBg : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            widget.icon,
            size: widget.size,
            color: _hovering
                ? (widget.hoverColor ?? AppTheme.accentBlue)
                : defaultColor,
          ),
        ),
      ),
    );
  }
}

/// 图片缩略图，悬停时显示放大预览
class ImageThumbnail extends StatefulWidget {
  final File file;
  final Widget fallback;
  final double width;
  final double height;

  const ImageThumbnail({
    super.key,
    required this.file,
    required this.fallback,
    this.width = 56,
    this.height = 40,
  });

  @override
  State<ImageThumbnail> createState() => _ImageThumbnailState();
}

class _ImageThumbnailState extends State<ImageThumbnail> {
  OverlayEntry? _overlay;
  bool _hovering = false;
  Timer? _previewTimer;

  void _showPreview() {
    if (_overlay != null) return;
    if (!mounted || !_hovering || _overlay != null) return;
    _overlay = OverlayEntry(
      builder: (context) {
        final windowWidth = MediaQuery.sizeOf(context).width;
        return Align(
          alignment: const Alignment(1, -0.12),
          child: Padding(
            padding: EdgeInsets.only(right: windowWidth / 2 + 8),
            child: Material(
              color: Colors.transparent,
              child: Container(
                constraints: const BoxConstraints(
                  maxWidth: 480,
                  maxHeight: 410,
                ),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A1A),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(
                    widget.file,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => widget.fallback,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    Overlay.of(context).insert(_overlay!);
  }

  void _hidePreview() {
    _previewTimer?.cancel();
    _previewTimer = null;
    _overlay?.remove();
    _overlay = null;
  }

  @override
  void dispose() {
    _hidePreview();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        setState(() => _hovering = true);
        _previewTimer?.cancel();
        _previewTimer = Timer(const Duration(milliseconds: 180), _showPreview);
      },
      onExit: (_) {
        setState(() => _hovering = false);
        _hidePreview();
      },
      child: AnimatedScale(
        scale: _hovering ? 1.08 : 1,
        duration: const Duration(milliseconds: 150),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.file(
            widget.file,
            width: widget.width,
            height: widget.height,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => widget.fallback,
          ),
        ),
      ),
    );
  }
}
