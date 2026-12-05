import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

/// PE 资源图标提取器
/// 直接从 exe/dll 的 .rsrc 资源段提取 RT_GROUP_ICON / RT_ICON 中
/// 最大尺寸的原始 PNG 图标，零缩放、零转换损失。
///
/// 原理：现代 Windows 应用的 256x256 图标在 PE 资源中以 PNG 格式存储，
/// 直接读取资源字节即可获得原始高清 PNG，不需要经过系统图标缓存缩放。
class PeIconExtractor {
  PeIconExtractor._();

  /// PNG 文件签名：89 50 4E 47 0D 0A 1A 0A
  static const List<int> _pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

  /// 从 exe 提取最大尺寸的原始 PNG 图标字节，失败返回 null
  static Uint8List? extractLargestPng(String exePath) {
    int hModule = 0;
    try {
      // 以资源模块方式加载，不执行代码
      hModule = LoadLibraryEx(
        exePath.toNativeUtf16(),
        0,
        LOAD_LIBRARY_AS_IMAGE_RESOURCE | LOAD_LIBRARY_AS_DATAFILE,
      );
      if (hModule == 0) return null;

      // 尝试常见的图标组 ID（1-20，覆盖绝大多数应用）
      for (var groupId = 1; groupId <= 20; groupId++) {
        final png = _extractFromGroup(hModule, groupId);
        if (png != null) return png;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      if (hModule != 0) FreeLibrary(hModule);
    }
  }

  /// 从指定 RT_GROUP_ICON 资源组中提取最大尺寸的 PNG
  static Uint8List? _extractFromGroup(int hModule, int groupId) {
    // 查找 RT_GROUP_ICON 资源（类型=14）
    final hResInfo = FindResource(hModule, Pointer<Utf16>.fromAddress(groupId), RT_GROUP_ICON);
    if (hResInfo == 0) return null;

    final hResData = LoadResource(hModule, hResInfo);
    if (hResData == 0) return null;

    final pData = LockResource(hResData);
    if (pData == nullptr) return null;

    final dataSize = SizeofResource(hModule, hResInfo);
    if (dataSize < 6) return null; // GRPICONDIR 最小 6 字节

    // 解析 GRPICONDIR：idReserved(2) + idType(2) + idCount(2) + entries[]
    final bytes = pData.cast<Uint8>().asTypedList(dataSize);
    final idCount = bytes[4] | (bytes[5] << 8);
    if (idCount == 0) return null;

    // 遍历所有图标入口，找尺寸最大、位深最高的
    var bestId = 0;
    var bestSize = 0;
    var bestBitCount = 0;

    for (var i = 0; i < idCount; i++) {
      final offset = 6 + i * 14; // 每个 GRPICONDIRENTRY 14 字节
      if (offset + 14 > dataSize) break;

      // bWidth=0 / bHeight=0 表示 256x256
      var width = bytes[offset];
      var height = bytes[offset + 1];
      if (width == 0) width = 256;
      if (height == 0) height = 256;
      final size = width < height ? width : height;

      final bitCount = bytes[offset + 6] | (bytes[offset + 7] << 8);
      final iconId = bytes[offset + 12] | (bytes[offset + 13] << 8);

      if (size > bestSize || (size == bestSize && bitCount > bestBitCount)) {
        bestSize = size;
        bestBitCount = bitCount;
        bestId = iconId;
      }
    }

    if (bestId == 0) return null;

    // 加载对应的 RT_ICON 资源（类型=3）
    final hIconInfo = FindResource(hModule, Pointer<Utf16>.fromAddress(bestId), RT_ICON);
    if (hIconInfo == 0) return null;

    final hIconData = LoadResource(hModule, hIconInfo);
    if (hIconData == 0) return null;

    final pIconData = LockResource(hIconData);
    if (pIconData == nullptr) return null;

    final iconSize = SizeofResource(hModule, hIconInfo);
    if (iconSize < 8) return null;

    final iconBytes = pIconData.cast<Uint8>().asTypedList(iconSize);

    // 检查是否是 PNG 格式（前 8 字节签名）
    final isPng = iconBytes[0] == _pngSignature[0] &&
        iconBytes[1] == _pngSignature[1] &&
        iconBytes[2] == _pngSignature[2] &&
        iconBytes[3] == _pngSignature[3] &&
        iconBytes[4] == _pngSignature[4] &&
        iconBytes[5] == _pngSignature[5] &&
        iconBytes[6] == _pngSignature[6] &&
        iconBytes[7] == _pngSignature[7];

    if (isPng) {
      // 复制一份（原生内存在 FreeLibrary 后失效）
      return Uint8List.fromList(iconBytes);
    }

    // 不是 PNG（旧格式 BMP），返回 null 让 Shell 回退通道处理
    return null;
  }
}
