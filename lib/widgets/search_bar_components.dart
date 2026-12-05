import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

/// 顶部圆形操作按钮（带悬停阴影效果）
class TopActionButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final Color? bgColor;
  final Gradient? gradient;
  final Color iconColor;
  final VoidCallback? onTap;
  final String? label; // 优先显示文字（如用户头像首字母）

  const TopActionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.bgColor,
    this.gradient,
    required this.iconColor,
    this.onTap,
    this.label,
  });

  @override
  State<TopActionButton> createState() => _TopActionButtonState();
}

class _TopActionButtonState extends State<TopActionButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Tooltip(
          message: widget.tooltip,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: widget.gradient,
              color: widget.gradient != null ? null : widget.bgColor,
              borderRadius: BorderRadius.circular(12),
              boxShadow: _hover
                  ? [
                      BoxShadow(
                        color: (widget.bgColor ?? Colors.black).withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: widget.label != null
                ? Center(
                    child: Text(
                      widget.label!,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: widget.iconColor,
                      ),
                    ),
                  )
                : Icon(widget.icon, size: 20, color: widget.iconColor),
          ),
        ),
      ),
    );
  }
}

/// 满宽固定高的透明窗口拖动条（按下即拖，无延迟）
class WindowDragBar extends StatelessWidget {
  final double height;

  const WindowDragBar({super.key, this.height = 18});

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => windowManager.startDragging(),
      child: SizedBox(width: double.infinity, height: height),
    );
  }
}

/// 可拖拽标题区域（长按 120ms 后触发窗口拖拽）
class DraggableTitleArea extends StatefulWidget {
  final Widget child;

  const DraggableTitleArea({super.key, required this.child});

  @override
  State<DraggableTitleArea> createState() => _DraggableTitleAreaState();
}

class _DraggableTitleAreaState extends State<DraggableTitleArea> {
  Object? _dragToken;
  static const int _dragDelayMs = 120;

  @override
  void dispose() {
    _dragToken = null;
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent event) {
    final token = Object();
    _dragToken = token;
    Future.delayed(const Duration(milliseconds: _dragDelayMs), () {
      if (_dragToken == token && mounted) {
        windowManager.startDragging();
      }
    });
  }

  void _onPointerUp(PointerUpEvent event) {
    _dragToken = null;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _onPointerDown,
            onPointerUp: _onPointerUp,
            onPointerCancel: (_) => _dragToken = null,
            child: const SizedBox.expand(),
          ),
        ),
        widget.child,
      ],
    );
  }
}
