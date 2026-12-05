import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

// ==================== COM 接口 FFI 声明 ====================

/// CoCreateInstance
typedef _CoCreateInstanceNative = Int32 Function(
    Pointer<GUID> rclsid, Pointer pUnkOuter, Uint32 dwClsContext,
    Pointer<GUID> riid, Pointer<Pointer> ppv);
typedef _CoCreateInstanceDart = int Function(
    Pointer<GUID> rclsid, Pointer pUnkOuter, int dwClsContext,
    Pointer<GUID> riid, Pointer<Pointer> ppv);

/// IShellLinkW::GetPath (vtable index 3)
typedef _ShellLinkGetPathNative = Int32 Function(
    Pointer self, Pointer<Utf16> pszFile, Int32 cch,
    Pointer<WIN32_FIND_DATA> pfd, Uint32 fFlags);
typedef _ShellLinkGetPathDart = int Function(
    Pointer self, Pointer<Utf16> pszFile, int cch,
    Pointer<WIN32_FIND_DATA> pfd, int fFlags);

/// IPersistFile::Load (vtable index 5)
typedef _PersistFileLoadNative = Int32 Function(
    Pointer self, Pointer<Utf16> pszFileName, Uint32 dwMode);
typedef _PersistFileLoadDart = int Function(
    Pointer self, Pointer<Utf16> pszFileName, int dwMode);

// CLSID_ShellLink = {00021401-0000-0000-C000-000000000046}
const int _clsidShellLinkData1 = 0x00021401;
const int _clsidShellLinkData2 = 0x0000;
const int _clsidShellLinkData3 = 0x0000;
// Data4: C0 00 00 00 00 00 00 46 -> 小端 uint64
const int _clsidShellLinkData4 = 0x46000000000000C0;

// IID_IShellLinkW = {000214F9-0000-0000-C000-000000000046}
const int _iidShellLinkData1 = 0x000214F9;
const int _iidShellLinkData2 = 0x0000;
const int _iidShellLinkData3 = 0x0000;
const int _iidShellLinkData4 = 0x46000000000000C0;

// IID_IPersistFile = {0000010B-0000-0000-C000-000000000046}
const int _iidPersistFileData1 = 0x0000010B;
const int _iidPersistFileData2 = 0x0000;
const int _iidPersistFileData3 = 0x0000;
const int _iidPersistFileData4 = 0x46000000000000C0;

const int _CLSCTX_INPROC_SERVER = 0x1;
const int _STGM_READ = 0x0;
const int _SLGP_UNCPRIORITY = 0x2;
const int _MAX_PATH = 260;

// IUnknown::Release (vtable index 2)
typedef _ReleaseNative = Int32 Function(Pointer self);
typedef _ReleaseDart = int Function(Pointer self);

int _getVtableFunctionAddress(Pointer obj, int index) {
  final vtable = obj.cast<Pointer<IntPtr>>().value;
  return vtable.cast<IntPtr>()[index];
}

void _safeRelease(Pointer? obj) {
  if (obj == null || obj == nullptr) return;
  try {
    final release = Pointer<NativeFunction<_ReleaseNative>>
        .fromAddress(_getVtableFunctionAddress(obj, 2))
        .asFunction<_ReleaseDart>();
    release(obj);
  } catch (_) {}
}

void _fillGuid(Pointer<GUID> guid, int d1, int d2, int d3, int d4) {
  guid.ref.Data1 = d1;
  guid.ref.Data2 = d2;
  guid.ref.Data3 = d3;
  guid.ref.Data4 = d4;
}

/// .lnk 快捷方式解析器（使用 IShellLink COM 接口，最可靠）
class LnkResolver {
  LnkResolver._();
  static final LnkResolver instance = LnkResolver._();

  _Ole32Funcs? _ole32;

  _Ole32Funcs _loadOle32() {
    if (_ole32 != null) return _ole32!;
    final lib = DynamicLibrary.open('ole32.dll');
    _ole32 = _Ole32Funcs(
      lib.lookupFunction<_CoCreateInstanceNative, _CoCreateInstanceDart>(
          'CoCreateInstance'),
    );
    return _ole32!;
  }

  /// 解析 .lnk 文件的目标路径，失败返回 null
  String? resolve(String lnkPath) {
    if (!lnkPath.toLowerCase().endsWith('.lnk')) return lnkPath;

    Pointer? shellLink;
    Pointer? persistFile;

    try {
      final ole32 = _loadOle32();

      // 1. CoCreateInstance 创建 ShellLink
      final clsid = calloc<GUID>();
      final iidShellLink = calloc<GUID>();
      final ppv = calloc<Pointer>();
      _fillGuid(clsid, _clsidShellLinkData1, _clsidShellLinkData2,
          _clsidShellLinkData3, _clsidShellLinkData4);
      _fillGuid(iidShellLink, _iidShellLinkData1, _iidShellLinkData2,
          _iidShellLinkData3, _iidShellLinkData4);

      try {
        final hr = ole32.coCreateInstance(
          clsid,
          nullptr,
          _CLSCTX_INPROC_SERVER,
          iidShellLink,
          ppv,
        );
        if (hr != 0 || ppv.value == nullptr) return null;
        shellLink = ppv.value;
      } finally {
        calloc.free(clsid);
        calloc.free(iidShellLink);
        calloc.free(ppv);
      }

      // 2. QueryInterface 获取 IPersistFile
      final qi = Pointer<NativeFunction<_QueryInterfaceNative>>
          .fromAddress(_getVtableFunctionAddress(shellLink, 0))
          .asFunction<_QueryInterfaceDart>();
      final iidPersist = calloc<GUID>();
      final ppvPersist = calloc<Pointer>();
      _fillGuid(iidPersist, _iidPersistFileData1, _iidPersistFileData2,
          _iidPersistFileData3, _iidPersistFileData4);
      try {
        final hrQi = qi(shellLink, iidPersist, ppvPersist);
        if (hrQi != 0 || ppvPersist.value == nullptr) return null;
        persistFile = ppvPersist.value;
      } finally {
        calloc.free(iidPersist);
        calloc.free(ppvPersist);
      }

      // 3. IPersistFile::Load 加载 .lnk
      final load = Pointer<NativeFunction<_PersistFileLoadNative>>
          .fromAddress(_getVtableFunctionAddress(persistFile, 5))
          .asFunction<_PersistFileLoadDart>();
      final pszLnk = lnkPath.toNativeUtf16();
      try {
        final hrLoad = load(persistFile, pszLnk, _STGM_READ);
        if (hrLoad != 0) return null;
      } finally {
        calloc.free(pszLnk);
      }

      // 4. IShellLink::GetPath 获取目标路径
      final getPath = Pointer<NativeFunction<_ShellLinkGetPathNative>>
          .fromAddress(_getVtableFunctionAddress(shellLink, 3))
          .asFunction<_ShellLinkGetPathDart>();
      final pszTarget = calloc<Uint16>(_MAX_PATH).cast<Utf16>();
      final fd = calloc<WIN32_FIND_DATA>();
      try {
        final hrPath = getPath(
          shellLink,
          pszTarget,
          _MAX_PATH,
          fd,
          _SLGP_UNCPRIORITY,
        );
        if (hrPath != 0) return null;
        final target = pszTarget.toDartString();
        return target.isNotEmpty ? target : null;
      } finally {
        calloc.free(pszTarget);
        calloc.free(fd);
      }
    } catch (_) {
      return null;
    } finally {
      _safeRelease(persistFile);
      _safeRelease(shellLink);
    }
  }
}

class _Ole32Funcs {
  final _CoCreateInstanceDart coCreateInstance;
  _Ole32Funcs(this.coCreateInstance);
}

// IUnknown::QueryInterface (vtable index 0)
typedef _QueryInterfaceNative = Int32 Function(
    Pointer self, Pointer<GUID> riid, Pointer<Pointer> ppv);
typedef _QueryInterfaceDart = int Function(
    Pointer self, Pointer<GUID> riid, Pointer<Pointer> ppv);
