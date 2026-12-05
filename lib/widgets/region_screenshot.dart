import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// 区域截图全屏遮罩
/// 显示全屏截图背景，用户拖拽框选区域，完成后回调裁剪后的图片
class RegionScreenshot extends StatefulWidget {
  final ui.Image fullScreen;
  final ValueChanged<ui.Image?> onComplete;

  const RegionScreenshot({
    super.key,
    required this.fullScreen,
    required this.onComplete,
  });

  @override
  State<RegionScreenshot> createState() => _RegionScreenshotState();
}

class _RegionScreenshotState extends State<RegionScreenshot> {
  Offset? _startPoint;
  Offset? _currentPoint;
  bool _isSelecting = false;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Listener(
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerUp,
        child: Stack(
          children: [
            // 全屏截图背景
            Positioned.fill(
              child: RawImage(
                image: widget.fullScreen,
                fit: BoxFit.fill,
              ),
            ),
            // 半透明遮罩 + 选框挖空
            Positioned.fill(
              child: CustomPaint(
                painter: _MaskPainter(
                  selectedRect: _selectedRect,
                ),
              ),
            ),
            // 尺寸提示
            if (_selectedRect != null && _selectedRect!.width > 5 && _selectedRect!.height > 5)
              Positioned(
                left: _selectedRect!.left,
                top: _selectedRect!.top - 24,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${_selectedRect!.width.toInt()} × ${_selectedRect!.height.toInt()}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            // 底部提示
            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '拖拽选择区域，ESC 取消',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Rect? get _selectedRect {
    if (_startPoint == null || _currentPoint == null) return null;
    return Rect.fromPoints(_startPoint!, _currentPoint!);
  }

  void _onPointerDown(PointerDownEvent event) {
    setState(() {
      _startPoint = event.position;
      _currentPoint = event.position;
      _isSelecting = true;
    });
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_isSelecting) return;
    setState(() {
      _currentPoint = event.position;
    });
  }

  Future<void> _onPointerUp(PointerUpEvent event) async {
    if (!_isSelecting) return;
    _isSelecting = false;

    final rect = _selectedRect;
    if (rect == null || rect.width < 5 || rect.height < 5) {
      widget.onComplete(null);
      return;
    }

    // 从全屏截图中裁剪选中区域
    final cropped = await _cropImage(widget.fullScreen, rect);
    widget.onComplete(cropped);
  }

  /// 从 ui.Image 中裁剪指定区域
  Future<ui.Image?> _cropImage(ui.Image source, Rect rect) async {
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      // 计算源图像和屏幕的缩放比例
      final scaleX = source.width / MediaQuery.of(context).size.width;
      final scaleY = source.height / MediaQuery.of(context).size.height;

      final srcRect = Rect.fromLTWH(
        rect.left * scaleX,
        rect.top * scaleY,
        rect.width * scaleX,
        rect.height * scaleY,
      );

      final dstRect = Rect.fromLTWH(0, 0, rect.width, rect.height);

      canvas.drawImageRect(source, srcRect, dstRect, Paint());

      final picture = recorder.endRecording();
      return await picture.toImage(rect.width.toInt(), rect.height.toInt());
    } catch (_) {
      return null;
    }
  }
}

/// 遮罩绘制器：选框外部半透明黑色，选框内部透明
class _MaskPainter extends CustomPainter {
  final Rect? selectedRect;

  _MaskPainter({this.selectedRect});

  @override
  void paint(Canvas canvas, Size size) {
    final maskPaint = Paint()..color = Colors.black.withValues(alpha: 0.5);

    if (selectedRect == null) {
      canvas.drawRect(Offset.zero & size, maskPaint);
      return;
    }

    // 用 Path 绘制选框外部区域（挖空选框）
    final path = Path()
      ..addRect(Offset.zero & size)
      ..addRect(selectedRect!)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, maskPaint);

    // 选框边框
    final borderPaint = Paint()
      ..color = const Color(0xFF4A90D9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(selectedRect!, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _MaskPainter oldDelegate) {
    return oldDelegate.selectedRect != selectedRect;
  }
}
