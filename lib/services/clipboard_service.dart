import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

/// 剪贴板图片服务
/// 使用 win32 API 读取剪贴板中的图片，支持保存为文件
class ClipboardService {
  ClipboardService._();
  static final ClipboardService instance = ClipboardService._();

  int get _pngFormat {
    final name = 'PNG'.toNativeUtf16();
    try {
      return RegisterClipboardFormat(name);
    } finally {
      calloc.free(name);
    }
  }

  /// 检查剪贴板中是否有图片
  bool hasImage() {
    if (OpenClipboard(0) == 0) return false;
    try {
      return IsClipboardFormatAvailable(_pngFormat) != 0 ||
          IsClipboardFormatAvailable(CF_DIBV5) != 0 ||
          IsClipboardFormatAvailable(CF_DIB) != 0;
    } finally {
      CloseClipboard();
    }
  }

  /// 从剪贴板读取图片
  Future<ui.Image?> getImage() async {
    if (OpenClipboard(0) == 0) return null;
    try {
      final png = await _readPng();
      if (png != null) return png;

      final dibV5 = await _readDib(CF_DIBV5);
      if (dibV5 != null) return dibV5;

      return await _readDib(CF_DIB);
    } catch (_) {
      return null;
    } finally {
      CloseClipboard();
    }
  }

  Future<ui.Image?> _readPng() async {
    final hData = GetClipboardData(_pngFormat);
    if (hData == 0) return null;

    final hMemPtr = Pointer.fromAddress(hData);
    final size = GlobalSize(hMemPtr);
    if (size <= 0) return null;

    final data = GlobalLock(hMemPtr);
    if (data == nullptr) return null;
    try {
      final bytes = Uint8List.fromList(data.cast<Uint8>().asTypedList(size));
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        return frame.image;
      } finally {
        codec.dispose();
      }
    } finally {
      GlobalUnlock(hMemPtr);
    }
  }

  Future<ui.Image?> _readDib(int format) async {
    final hData = GetClipboardData(format);
    if (hData == 0) return null;

    final hMemPtr = Pointer.fromAddress(hData);
    final pBits = GlobalLock(hMemPtr);
    if (pBits == nullptr) return null;

    try {
      return await _dibToImage(pBits);
    } finally {
      GlobalUnlock(hMemPtr);
    }
  }

  /// 将 DIB（设备无关位图）转换为 ui.Image
  Future<ui.Image?> _dibToImage(Pointer pBits) async {
    final bmi = pBits.cast<BITMAPINFO>();
    final header = bmi.ref.bmiHeader;

    var width = header.biWidth;
    var height = header.biHeight;
    final bitCount = header.biBitCount;
    final compression = header.biCompression;

    // 高度为负表示顶向下（top-down），为正表示底向上（bottom-up）
    final isTopDown = height < 0;
    height = height.abs();

    if (width <= 0 || height <= 0) return null;

    final isRgb = compression == BI_RGB;
    final isBitfields = compression == BI_BITFIELDS && bitCount == 32;
    if ((bitCount != 24 && bitCount != 32) || (!isRgb && !isBitfields)) {
      return null;
    }

    // BITMAPINFOHEADER 的 BI_BITFIELDS 掩码紧跟在 40 字节头部之后。
    final hasExternalMasks = isBitfields && header.biSize == 40;
    final pixelOffset = header.biSize + (hasExternalMasks ? 12 : 0);
    final pixelPtr = pBits.cast<Uint8>().elementAt(pixelOffset);
    final pixelCount = width * height;
    final rgba = Uint8List(pixelCount * 4);
    final bytesPerPixel = bitCount ~/ 8;
    final rowStride = ((width * bitCount + 31) ~/ 32) * 4;
    final masks = isBitfields ? _readColorMasks(pBits, header.biSize) : null;

    for (var targetRow = 0; targetRow < height; targetRow++) {
      final sourceRow = isTopDown ? targetRow : height - 1 - targetRow;
      for (var col = 0; col < width; col++) {
        final sourceOffset = sourceRow * rowStride + col * bytesPerPixel;
        final targetOffset = (targetRow * width + col) * 4;
        if (masks != null) {
          final value = pixelPtr.cast<Uint32>()[sourceOffset ~/ 4];
          rgba[targetOffset] = _extractChannel(value, masks.$1);
          rgba[targetOffset + 1] = _extractChannel(value, masks.$2);
          rgba[targetOffset + 2] = _extractChannel(value, masks.$3);
          final alpha = masks.$4 == 0 ? 255 : _extractChannel(value, masks.$4);
          rgba[targetOffset + 3] = alpha == 0 ? 255 : alpha;
        } else {
          rgba[targetOffset] = pixelPtr[sourceOffset + 2];
          rgba[targetOffset + 1] = pixelPtr[sourceOffset + 1];
          rgba[targetOffset + 2] = pixelPtr[sourceOffset];
          final alpha = bitCount == 32 ? pixelPtr[sourceOffset + 3] : 255;
          rgba[targetOffset + 3] = alpha == 0 ? 255 : alpha;
        }
      }
    }

    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      width,
      height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return await completer.future;
  }

  (int, int, int, int) _readColorMasks(Pointer pBits, int headerSize) {
    final masks = pBits.cast<Uint8>().elementAt(40).cast<Uint32>();
    final alphaMask = headerSize >= 56 ? masks[3] : 0;
    return (masks[0], masks[1], masks[2], alphaMask);
  }

  int _extractChannel(int value, int mask) {
    if (mask == 0) return 0;
    var shift = 0;
    var shiftedMask = mask;
    while ((shiftedMask & 1) == 0) {
      shiftedMask >>= 1;
      shift++;
    }
    final channel = ((value & mask) >> shift) * 255 ~/ shiftedMask;
    return channel.clamp(0, 255).toInt();
  }

  /// 将 ui.Image 编码为 PNG 字节数据
  Future<Uint8List?> encodePng(ui.Image image) async {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  /// 保存图片到指定路径
  Future<String?> saveImage(ui.Image image, String filePath) async {
    try {
      final pngData = await encodePng(image);
      if (pngData == null) return null;
      final file = File(filePath);
      await file.writeAsBytes(pngData);
      return filePath;
    } catch (_) {
      return null;
    }
  }

  /// 保存到系统下载目录，自动生成文件名（时间戳）
  Future<String?> saveToDownloads(ui.Image image) async {
    final userProfile = Platform.environment['USERPROFILE'];
    if (userProfile == null) return null;
    final filePath = _buildImagePath('$userProfile\\Downloads', 0);
    return saveImage(image, filePath);
  }

  /// 批量保存图片到指定目录，返回成功保存的完整路径。
  Future<List<String>> saveImagesToDirectory(
    List<ui.Image> images,
    String directoryPath,
  ) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final savedPaths = <String>[];
    for (var index = 0; index < images.length; index++) {
      final filePath = _buildImagePath(directoryPath, index, timestamp);
      final savedPath = await saveImage(images[index], filePath);
      if (savedPath != null) savedPaths.add(savedPath);
    }
    return savedPaths;
  }

  String _buildImagePath(String directoryPath, int index, [int? timestamp]) {
    final batchTime = timestamp ?? DateTime.now().millisecondsSinceEpoch;
    final suffix = index == 0 ? '' : '_${index + 1}';
    return '$directoryPath\\粘贴图片_$batchTime$suffix.png';
  }

  /// 截取整个屏幕
  Future<ui.Image?> captureScreen() async {
    try {
      final hDesktopWnd = GetDesktopWindow();
      final hdcScreen = GetWindowDC(hDesktopWnd);
      if (hdcScreen == 0) return null;

      try {
        // 获取屏幕尺寸
        final screenWidth = GetSystemMetrics(SM_CXSCREEN);
        final screenHeight = GetSystemMetrics(SM_CYSCREEN);
        if (screenWidth <= 0 || screenHeight <= 0) return null;

        // 创建兼容 DC 和位图
        final hdcMem = CreateCompatibleDC(hdcScreen);
        if (hdcMem == 0) return null;

        final hBitmap = CreateCompatibleBitmap(
          hdcScreen,
          screenWidth,
          screenHeight,
        );
        if (hBitmap == 0) {
          DeleteDC(hdcMem);
          return null;
        }

        final hOldBitmap = SelectObject(hdcMem, hBitmap);

        // 复制屏幕内容
        BitBlt(
          hdcMem,
          0,
          0,
          screenWidth,
          screenHeight,
          hdcScreen,
          0,
          0,
          SRCCOPY,
        );

        // 读取位图像素
        final image = await _hbitmapToImage(hBitmap, screenWidth, screenHeight);

        // 清理
        SelectObject(hdcMem, hOldBitmap);
        DeleteObject(hBitmap);
        DeleteDC(hdcMem);

        return image;
      } finally {
        ReleaseDC(hDesktopWnd, hdcScreen);
      }
    } catch (_) {
      return null;
    }
  }

  /// 将 HBITMAP 转换为 ui.Image
  Future<ui.Image?> _hbitmapToImage(int hBitmap, int width, int height) async {
    final bi = calloc<BITMAPINFO>();
    bi.ref.bmiHeader.biSize = sizeOf<BITMAPINFOHEADER>();
    bi.ref.bmiHeader.biWidth = width;
    bi.ref.bmiHeader.biHeight = -height; // 顶向下
    bi.ref.bmiHeader.biPlanes = 1;
    bi.ref.bmiHeader.biBitCount = 32;
    bi.ref.bmiHeader.biCompression = BI_RGB;

    final pixelCount = width * height;
    final pixels = calloc<Uint32>(pixelCount);

    final hdc = GetDC(NULL);
    GetDIBits(hdc, hBitmap, 0, height, pixels, bi, DIB_RGB_COLORS);
    ReleaseDC(NULL, hdc);

    // BGRA -> RGBA
    final rgba = Uint8List(pixelCount * 4);
    for (var i = 0; i < pixelCount; i++) {
      final p = pixels[i];
      rgba[i * 4] = (p & 0x00FF0000) >> 16;
      rgba[i * 4 + 1] = (p & 0x0000FF00) >> 8;
      rgba[i * 4 + 2] = p & 0x000000FF;
      rgba[i * 4 + 3] = (p & 0xFF000000) >> 24;
    }

    calloc.free(pixels);
    calloc.free(bi);

    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      width,
      height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return await completer.future;
  }

  /// 清空剪贴板
  Future<void> clear() async {
    if (OpenClipboard(0) == 0) return;
    try {
      EmptyClipboard();
    } finally {
      CloseClipboard();
    }
  }

  /// 复制图片到剪贴板
  Future<bool> copyImage(ui.Image image) async {
    try {
      final byteData = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (byteData == null) return false;

      final width = image.width;
      final height = image.height;

      // 分配 DIB 内存
      final headerSize = sizeOf<BITMAPINFOHEADER>();
      final pixelSize = width * height * 4;
      final hMem = GlobalAlloc(GMEM_MOVEABLE, headerSize + pixelSize);
      if (hMem == nullptr) return false;

      final pMem = GlobalLock(hMem);
      if (pMem == nullptr) {
        GlobalFree(hMem);
        return false;
      }

      try {
        // 填写 BITMAPINFOHEADER
        final bmi = pMem.cast<BITMAPINFO>();
        bmi.ref.bmiHeader.biSize = headerSize;
        bmi.ref.bmiHeader.biWidth = width;
        bmi.ref.bmiHeader.biHeight = -height; // 顶向下
        bmi.ref.bmiHeader.biPlanes = 1;
        bmi.ref.bmiHeader.biBitCount = 32;
        bmi.ref.bmiHeader.biCompression = BI_RGB;
        bmi.ref.bmiHeader.biSizeImage = pixelSize;

        // 复制像素数据（RGBA -> BGRA）
        final src = byteData.buffer.asUint8List();
        final dst = pMem.cast<Uint8>().elementAt(headerSize);
        for (var i = 0; i < pixelSize; i += 4) {
          dst[i] = src[i + 2]; // B
          dst[i + 1] = src[i + 1]; // G
          dst[i + 2] = src[i]; // R
          dst[i + 3] = src[i + 3]; // A
        }
      } finally {
        GlobalUnlock(hMem);
      }

      // 写入剪贴板
      if (OpenClipboard(0) == 0) {
        GlobalFree(hMem);
        return false;
      }
      try {
        EmptyClipboard();
        final result = SetClipboardData(CF_DIB, hMem.address);
        return result != 0;
      } finally {
        CloseClipboard();
      }
    } catch (_) {
      return false;
    }
  }
}
