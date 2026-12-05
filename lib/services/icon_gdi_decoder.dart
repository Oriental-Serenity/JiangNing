import 'dart:async';
import 'dart:ffi';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

/// GDI 位图解码器：HBITMAP/HICON → Flutter ui.Image
/// 独立职责：只负责像素解码，不涉及图标提取策略
class IconGdiDecoder {
  IconGdiDecoder._();

  /// HBITMAP -> ui.Image（正确处理 32 位 alpha 通道和预乘 alpha）
  static Future<ui.Image?> hbmpToImage(int hbmp) async {
    final bmp = calloc<BITMAP>();
    try {
      if (GetObject(hbmp, sizeOf<BITMAP>(), bmp) == 0) return null;

      final width = bmp.ref.bmWidth;
      final height = bmp.ref.bmHeight;
      final bitCount = bmp.ref.bmBitsPixel;
      if (width <= 0 || height <= 0) return null;

      final bi = calloc<BITMAPINFO>();
      bi.ref.bmiHeader.biSize = sizeOf<BITMAPINFOHEADER>();
      bi.ref.bmiHeader.biWidth = width;
      bi.ref.bmiHeader.biHeight = -height;
      bi.ref.bmiHeader.biPlanes = 1;
      bi.ref.bmiHeader.biBitCount = 32;
      bi.ref.bmiHeader.biCompression = BI_RGB;

      final pixelCount = width * height;
      final pixels = calloc<Uint32>(pixelCount);

      final hdc = GetDC(NULL);
      GetDIBits(hdc, hbmp, 0, height, pixels, bi, DIB_RGB_COLORS);
      ReleaseDC(NULL, hdc);

      // 检测 alpha 通道是否有效
      var hasValidAlpha = bitCount == 32;
      if (hasValidAlpha) {
        var alphaSum = 0;
        for (var i = 0; i < pixelCount; i++) {
          alphaSum += (pixels[i] & 0xFF000000) >> 24;
        }
        final avgAlpha = alphaSum ~/ pixelCount;
        if (avgAlpha == 0 || avgAlpha == 255) {
          hasValidAlpha = false;
        }
      }

      final rgba = Uint8List(pixelCount * 4);
      for (var i = 0; i < pixelCount; i++) {
        final p = pixels[i];
        final a = hasValidAlpha ? ((p & 0xFF000000) >> 24) : 255;
        var r = (p & 0x00FF0000) >> 16;
        var g = (p & 0x0000FF00) >> 8;
        var b = p & 0x000000FF;
        // 预乘 alpha 还原
        if (hasValidAlpha && a > 0 && a < 255) {
          r = (r * 255) ~/ a;
          g = (g * 255) ~/ a;
          b = (b * 255) ~/ a;
          if (r > 255) r = 255;
          if (g > 255) g = 255;
          if (b > 255) b = 255;
        }
        rgba[i * 4] = r;
        rgba[i * 4 + 1] = g;
        rgba[i * 4 + 2] = b;
        rgba[i * 4 + 3] = a;
      }

      calloc.free(pixels);
      calloc.free(bi);

      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(rgba, width, height, ui.PixelFormat.rgba8888, completer.complete);
      return await completer.future;
    } finally {
      calloc.free(bmp);
    }
  }

  /// HICON -> ui.Image（优先用颜色位图，无有效 alpha 时用掩码重建透明通道）
  static Future<ui.Image?> hiconToImage(int hIcon) async {
    final iconInfo = calloc<ICONINFO>();
    try {
      if (GetIconInfo(hIcon, iconInfo) == 0) return null;
      final hbmColor = iconInfo.ref.hbmColor;
      final hbmMask = iconInfo.ref.hbmMask;
      try {
        if (hbmColor == 0) return null;
        // 优先尝试直接解码颜色位图（32位带alpha时效果最好）
        final direct = await hbmpToImage(hbmColor);
        if (direct != null) return direct;
        // 直接解码失败，用掩码重建透明通道
        return _hiconWithMask(hbmColor, hbmMask);
      } finally {
        if (hbmColor != 0) DeleteObject(hbmColor);
        if (hbmMask != 0) DeleteObject(hbmMask);
      }
    } finally {
      calloc.free(iconInfo);
    }
  }

  /// 用掩码位图重建 HICON 的透明通道
  static Future<ui.Image?> _hiconWithMask(int hbmColor, int hbmMask) async {
    final bmp = calloc<BITMAP>();
    try {
      GetObject(hbmColor, sizeOf<BITMAP>(), bmp);
      final width = bmp.ref.bmWidth;
      final height = bmp.ref.bmHeight;
      if (width <= 0 || height <= 0) return null;

      final bi = calloc<BITMAPINFO>();
      bi.ref.bmiHeader.biSize = sizeOf<BITMAPINFOHEADER>();
      bi.ref.bmiHeader.biWidth = width;
      bi.ref.bmiHeader.biHeight = -height;
      bi.ref.bmiHeader.biPlanes = 1;
      bi.ref.bmiHeader.biBitCount = 32;
      bi.ref.bmiHeader.biCompression = BI_RGB;

      final pixelCount = width * height;
      final pixels = calloc<Uint32>(pixelCount);
      final hdc = GetDC(NULL);
      GetDIBits(hdc, hbmColor, 0, height, pixels, bi, DIB_RGB_COLORS);
      ReleaseDC(NULL, hdc);

      final maskPixels = extractMaskPixels(hbmMask, width, height);
      final rgba = Uint8List(pixelCount * 4);
      for (var i = 0; i < pixelCount; i++) {
        final p = pixels[i];
        final maskBit = maskPixels != null ? maskPixels[i] : 0;
        rgba[i * 4] = (p & 0x00FF0000) >> 16;
        rgba[i * 4 + 1] = (p & 0x0000FF00) >> 8;
        rgba[i * 4 + 2] = p & 0x000000FF;
        rgba[i * 4 + 3] = maskBit == 1 ? 0 : 255;
      }

      calloc.free(pixels);
      calloc.free(bi);

      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(rgba, width, height, ui.PixelFormat.rgba8888, completer.complete);
      return await completer.future;
    } finally {
      calloc.free(bmp);
    }
  }

  /// 从掩码位图提取像素（1位单色位图，每行按4字节对齐）
  static List<int>? extractMaskPixels(int hbmMask, int width, int height) {
    if (hbmMask == 0) return null;
    try {
      final bi = calloc<BITMAPINFO>();
      bi.ref.bmiHeader.biSize = sizeOf<BITMAPINFOHEADER>();
      bi.ref.bmiHeader.biWidth = width;
      bi.ref.bmiHeader.biHeight = -height;
      bi.ref.bmiHeader.biPlanes = 1;
      bi.ref.bmiHeader.biBitCount = 1;
      bi.ref.bmiHeader.biCompression = BI_RGB;

      final stride = ((width + 31) ~/ 32) * 4;
      final maskSize = stride * height;
      final maskData = calloc<Uint8>(maskSize);

      final hdc = GetDC(NULL);
      GetDIBits(hdc, hbmMask, 0, height, maskData, bi, DIB_RGB_COLORS);
      ReleaseDC(NULL, hdc);

      final result = List<int>.filled(width * height, 0);
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final byteIndex = y * stride + (x ~/ 8);
          final bitIndex = 7 - (x % 8);
          result[y * width + x] = (maskData[byteIndex] >> bitIndex) & 1;
        }
      }

      calloc.free(maskData);
      calloc.free(bi);
      return result;
    } catch (_) {
      return null;
    }
  }
}
