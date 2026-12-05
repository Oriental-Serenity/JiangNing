import 'dart:async';
import 'dart:ffi';
import 'dart:ui' as ui;

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:win32/win32.dart';

import 'icon_gdi_decoder.dart';
import 'pe_icon_extractor.dart';
import 'windows_icon_channel.dart';

// ==================== SIZE 结构体 ====================

final class SIZE extends Struct {
  @Int32()
  external int cx;
  @Int32()
  external int cy;
}

// ==================== IShellItemImageFactory FFI 声明 ====================

typedef _SHCreateItemFromParsingNameNative = Int32 Function(
  Pointer<Utf16> pszPath,
  Pointer pbc,
  Pointer<GUID> riid,
  Pointer<Pointer> ppv,
);
typedef _SHCreateItemFromParsingNameDart = int Function(
  Pointer<Utf16> pszPath,
  Pointer pbc,
  Pointer<GUID> riid,
  Pointer<Pointer> ppv,
);

typedef _QueryInterfaceNative = Int32 Function(
  Pointer self,
  Pointer<GUID> riid,
  Pointer<Pointer> ppv,
);
typedef _QueryInterfaceDart = int Function(
  Pointer self,
  Pointer<GUID> riid,
  Pointer<Pointer> ppv,
);

typedef _ReleaseNative = Int32 Function(Pointer self);
typedef _ReleaseDart = int Function(Pointer self);

typedef _GetImageNative = Int32 Function(
  Pointer self,
  SIZE size,
  Uint32 flags,
  Pointer<IntPtr> phbm,
);
typedef _GetImageDart = int Function(
  Pointer self,
  SIZE size,
  int flags,
  Pointer<IntPtr> phbm,
);

const int _SIIGBF_BIGGERSIZEOK = 0x00000001;
const int _SIIGBF_ICONONLY = 0x00000004;

// ==================== SHGetImageList FFI 声明 ====================

typedef _SHGetImageListNative = Int32 Function(
  Int32 iImageList,
  Pointer<GUID> riid,
  Pointer<Pointer> ppv,
);
typedef _SHGetImageListDart = int Function(
  int iImageList,
  Pointer<GUID> riid,
  Pointer<Pointer> ppv,
);

typedef _IImageListGetIconNative = Int32 Function(
  Pointer self,
  Int32 i,
  Uint32 flags,
  Pointer<IntPtr> picon,
);
typedef _IImageListGetIconDart = int Function(
  Pointer self,
  int i,
  int flags,
  Pointer<IntPtr> picon,
);

// SHIL_EXTRALARGE = 2 (48x48 系统大图标)，不强制 256
const int _SHIL_EXTRALARGE = 2;
const int _ILD_TRANSPARENT = 0x00000001;

const int _iidImageListData1 = 0x46EB5926;
const int _iidImageListData2 = 0x582E;
const int _iidImageListData3 = 0x4017;
const int _iidImageListData4 = 0x20182B8EFEE8DF9F;

const int _iidShellItemData1 = 0x43826D1E;
const int _iidShellItemData2 = 0xE718;
const int _iidShellItemData3 = 0x42EE;
const int _iidShellItemData4 = 0xFE7BC361E2A155BC;

const int _iidImageFactoryData1 = 0xBCC18B79;
const int _iidImageFactoryData2 = 0xBA16;
const int _iidImageFactoryData3 = 0x442F;
const int _iidImageFactoryData4 = 0xACC4A451691AC480;

_Shell32Funcs? _shell32;

class _Shell32Funcs {
  final _SHCreateItemFromParsingNameDart shCreateItemFromParsingName;
  final _SHGetImageListDart shGetImageList;
  _Shell32Funcs(this.shCreateItemFromParsingName, this.shGetImageList);
}

_Shell32Funcs _loadShell32() {
  if (_shell32 != null) return _shell32!;
  final lib = DynamicLibrary.open('shell32.dll');
  _shell32 = _Shell32Funcs(
    lib.lookupFunction<
      _SHCreateItemFromParsingNameNative,
      _SHCreateItemFromParsingNameDart
    >('SHCreateItemFromParsingName'),
    lib.lookupFunction<_SHGetImageListNative, _SHGetImageListDart>(
      'SHGetImageList',
    ),
  );
  return _shell32!;
}

int _getVtableFunctionAddress(Pointer obj, int index) {
  final vtable = obj.cast<Pointer<IntPtr>>().value;
  return vtable.cast<IntPtr>()[index];
}

/// Windows 文件真实图标提取器
/// 优先级：原生 getFileIcon(64) > PE资源原始PNG > Shell图标接口回退。
class IconExtractor {
  IconExtractor._();
  static final IconExtractor instance = IconExtractor._();

  final Map<String, ui.Image> _cache = {};

  Future<ui.Image?> getIcon(String filePath) async {
    if (_cache.containsKey(filePath)) return _cache[filePath];
    final image = await _extract(filePath);
    if (image != null) _cache[filePath] = image;
    return image;
  }

  Future<ui.Image?> _extract(String filePath) async {
    // 直接交给 Shell 处理快捷方式，保留 .lnk 自身声明的图标来源。
    final targetPath = filePath;

    final shellPng = await WindowsIconChannel.instance.getFileIcon(targetPath);
    if (shellPng != null) {
      try {
        final codec = await ui.instantiateImageCodec(shellPng);
        final frame = await codec.getNextFrame();
        debugPrint(
          '[IconExtractor] C++ Shell+WIC ${frame.image.width}x${frame.image.height}',
        );
        return frame.image;
      } catch (_) {}
    }

    // 通道 1：直接从 PE 资源提取最大尺寸原始 PNG，零缩放损失
    final pngBytes = PeIconExtractor.extractLargestPng(targetPath);
    if (pngBytes != null) {
      try {
        final codec = await ui.instantiateImageCodec(pngBytes);
        final frame = await codec.getNextFrame();
        debugPrint(
          '[IconExtractor] PE资源原始PNG ${frame.image.width}x${frame.image.height}',
        );
        return frame.image;
      } catch (_) {}
    }

    int bestHbmp = 0;
    int bestSize = 0;

    // 通道 2：IShellItemImageFactory 请求系统大图标尺寸 48（不强制 256）
    final hbmp1 = await _extractViaShellItemFactory(targetPath, 48);
    if (hbmp1 != 0) {
      final sz = _getBitmapSize(hbmp1);
      debugPrint('[IconExtractor] IShellItemImageFactory 返回 ${sz.$1}x${sz.$2}');
      final dim = sz.$1 < sz.$2 ? sz.$1 : sz.$2;
      if (dim > bestSize) {
        if (bestHbmp != 0) DeleteObject(bestHbmp);
        bestHbmp = hbmp1;
        bestSize = dim;
      } else {
        DeleteObject(hbmp1);
      }
    }

    // 通道 3：SHGetImageList SHIL_EXTRALARGE (48x48)
    if (bestSize < 48) {
      final hbmp2 = _extractViaImageList(targetPath);
      if (hbmp2 != 0) {
        final sz = _getBitmapSize(hbmp2);
        debugPrint('[IconExtractor] SHGetImageList 返回 ${sz.$1}x${sz.$2}');
        final dim = sz.$1 < sz.$2 ? sz.$1 : sz.$2;
        if (dim > bestSize) {
          if (bestHbmp != 0) DeleteObject(bestHbmp);
          bestHbmp = hbmp2;
          bestSize = dim;
        } else {
          DeleteObject(hbmp2);
        }
      }
    }

    if (bestHbmp != 0) {
      if (bestSize < 32) {
        debugPrint(
          '[IconExtractor] 警告：$targetPath 最高仅 ${bestSize}x$bestSize',
        );
      }
      try {
        return await IconGdiDecoder.hbmpToImage(bestHbmp);
      } finally {
        DeleteObject(bestHbmp);
      }
    }

    return await _extractFallbackIcon(targetPath);
  }

  (int, int) _getBitmapSize(int hbmp) {
    final bmp = calloc<BITMAP>();
    try {
      if (GetObject(hbmp, sizeOf<BITMAP>(), bmp) == 0) return (0, 0);
      return (bmp.ref.bmWidth, bmp.ref.bmHeight);
    } finally {
      calloc.free(bmp);
    }
  }

  Future<int> _extractViaShellItemFactory(String filePath, int size) async {
    Pointer? shellItem;
    Pointer? imageFactory;
    int hbmp = 0;

    try {
      final shell32 = _loadShell32();
      final pszPath = filePath.toNativeUtf16();
      final ppv = calloc<Pointer>();
      final riidShellItem = calloc<GUID>();
      riidShellItem.ref.Data1 = _iidShellItemData1;
      riidShellItem.ref.Data2 = _iidShellItemData2;
      riidShellItem.ref.Data3 = _iidShellItemData3;
      riidShellItem.ref.Data4 = _iidShellItemData4;

      try {
        final hr = shell32.shCreateItemFromParsingName(
          pszPath,
          nullptr,
          riidShellItem,
          ppv,
        );
        if (hr != 0 || ppv.value == nullptr) return 0;
        shellItem = ppv.value;

        final qi = Pointer<NativeFunction<_QueryInterfaceNative>>.fromAddress(
          _getVtableFunctionAddress(shellItem, 0),
        ).asFunction<_QueryInterfaceDart>();
        final riidFactory = calloc<GUID>();
        riidFactory.ref.Data1 = _iidImageFactoryData1;
        riidFactory.ref.Data2 = _iidImageFactoryData2;
        riidFactory.ref.Data3 = _iidImageFactoryData3;
        riidFactory.ref.Data4 = _iidImageFactoryData4;
        final ppvFactory = calloc<Pointer>();
        try {
          final hrQi = qi(shellItem, riidFactory, ppvFactory);
          if (hrQi != 0 || ppvFactory.value == nullptr) return 0;
          imageFactory = ppvFactory.value;
        } finally {
          calloc.free(riidFactory);
          calloc.free(ppvFactory);
        }

        final getImage = Pointer<NativeFunction<_GetImageNative>>.fromAddress(
          _getVtableFunctionAddress(imageFactory, 3),
        ).asFunction<_GetImageDart>();
        final sizeStruct = calloc<SIZE>();
        sizeStruct.ref.cx = size;
        sizeStruct.ref.cy = size;
        final phbm = calloc<IntPtr>();
        try {
          final flags = _SIIGBF_BIGGERSIZEOK | _SIIGBF_ICONONLY;
          final hrGet = getImage(imageFactory, sizeStruct.ref, flags, phbm);
          if (hrGet != 0 || phbm.value == 0) return 0;
          hbmp = phbm.value;
        } finally {
          calloc.free(sizeStruct);
          calloc.free(phbm);
        }
        return hbmp;
      } finally {
        calloc.free(pszPath);
        calloc.free(ppv);
        calloc.free(riidShellItem);
      }
    } catch (_) {
      if (hbmp != 0) DeleteObject(hbmp);
      return 0;
    } finally {
      if (imageFactory != null) {
        try {
          final release = Pointer<NativeFunction<_ReleaseNative>>.fromAddress(
            _getVtableFunctionAddress(imageFactory, 2),
          ).asFunction<_ReleaseDart>();
          release(imageFactory);
        } catch (_) {}
      }
      if (shellItem != null) {
        try {
          final release = Pointer<NativeFunction<_ReleaseNative>>.fromAddress(
            _getVtableFunctionAddress(shellItem, 2),
          ).asFunction<_ReleaseDart>();
          release(shellItem);
        } catch (_) {}
      }
    }
  }

  Pointer? _extraLargeImageList;

  int _extractViaImageList(String filePath) {
    try {
      final shell32 = _loadShell32();
      final shfi = calloc<SHFILEINFO>();
      final pszPath = filePath.toNativeUtf16();
      try {
        final hr = SHGetFileInfo(
          pszPath,
          0,
          shfi,
          sizeOf<SHFILEINFO>(),
          SHGFI_SYSICONINDEX | SHGFI_LARGEICON,
        );
        if (hr == 0) return 0;
        final iconIndex = shfi.ref.iIcon;
        if (iconIndex < 0) return 0;

        _extraLargeImageList ??= _getImageList(shell32, _SHIL_EXTRALARGE);
        var imageList = _extraLargeImageList;
        if (imageList == null || imageList == nullptr) return 0;

        final getIcon =
            Pointer<NativeFunction<_IImageListGetIconNative>>.fromAddress(
              _getVtableFunctionAddress(imageList, 10),
            ).asFunction<_IImageListGetIconDart>();
        final hIconPtr = calloc<IntPtr>();
        final result = getIcon(
          imageList,
          iconIndex,
          _ILD_TRANSPARENT,
          hIconPtr,
        );
        final hIcon = hIconPtr.value;
        calloc.free(hIconPtr);
        if (result != 0 || hIcon == 0) return 0;

        try {
          final iconInfo = calloc<ICONINFO>();
          try {
            if (GetIconInfo(hIcon, iconInfo) == 0) return 0;
            final hbmColor = iconInfo.ref.hbmColor;
            final hbmMask = iconInfo.ref.hbmMask;
            try {
              if (hbmColor == 0) return 0;
              final copied = CopyImage(
                hbmColor,
                IMAGE_BITMAP,
                0,
                0,
                LR_COPYRETURNORG,
              );
              return copied;
            } finally {
              if (hbmColor != 0) DeleteObject(hbmColor);
              if (hbmMask != 0) DeleteObject(hbmMask);
            }
          } finally {
            calloc.free(iconInfo);
          }
        } finally {
          DestroyIcon(hIcon);
        }
      } finally {
        calloc.free(pszPath);
        calloc.free(shfi);
      }
    } catch (_) {
      return 0;
    }
  }

  Pointer? _getImageList(_Shell32Funcs shell32, int imageListType) {
    try {
      final ppv = calloc<Pointer>();
      final riid = calloc<GUID>();
      riid.ref.Data1 = _iidImageListData1;
      riid.ref.Data2 = _iidImageListData2;
      riid.ref.Data3 = _iidImageListData3;
      riid.ref.Data4 = _iidImageListData4;
      try {
        final hr = shell32.shGetImageList(imageListType, riid, ppv);
        if (hr != 0) return null;
        return ppv.value;
      } finally {
        calloc.free(riid);
        calloc.free(ppv);
      }
    } catch (_) {
      return null;
    }
  }

  Future<ui.Image?> _extractFallbackIcon(String filePath) async {
    final shfi = calloc<SHFILEINFO>();
    final pszPath = filePath.toNativeUtf16();
    int hIcon = 0;
    try {
      final hr = SHGetFileInfo(
        pszPath,
        0,
        shfi,
        sizeOf<SHFILEINFO>(),
        SHGFI_ICON | SHGFI_LARGEICON,
      );
      if (hr == 0) return null;
      hIcon = shfi.ref.hIcon;
      if (hIcon == NULL) return null;
      return await IconGdiDecoder.hiconToImage(hIcon);
    } catch (_) {
      return null;
    } finally {
      if (hIcon != 0 && hIcon != NULL) DestroyIcon(hIcon);
      calloc.free(pszPath);
      calloc.free(shfi);
    }
  }
}
