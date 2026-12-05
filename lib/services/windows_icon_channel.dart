import 'dart:collection';
import 'dart:io';

import 'package:flutter/services.dart';

/// Windows 原生图标提取通道
/// 通过 MethodChannel 调用 Windows C++ Runner 中的
/// 原生 getFileIcon 实现，返回 PNG 图标字节。
///
/// 仅 Windows 平台可用；非 Windows 平台调用返回 null。
class WindowsIconChannel {
  WindowsIconChannel._();
  static final WindowsIconChannel instance = WindowsIconChannel._();

  static const MethodChannel _channel = MethodChannel('windows_app_icon');
  static const int _maxCacheEntries = 128;

  final LinkedHashMap<String, Uint8List> _memoryCache = LinkedHashMap();
  final Map<String, Future<Uint8List?>> _pending = {};
  Future<void> _extractQueue = Future.value();

  /// 从 exe / dll / .lnk 路径提取高清图标，返回 PNG 字节。
  ///
  /// [path] 目标文件路径，支持 .exe、.dll、.lnk（Shell 会自动解析快捷方式）。
  /// 失败（非 Windows 平台、通道未注册、提取失败）返回 null。
  Future<Uint8List?> getFileIcon(String path) async {
    if (!Platform.isWindows || path.isEmpty) return null;

    final cacheKey = path.toLowerCase();
    final cached = _memoryCache.remove(cacheKey);
    if (cached != null) {
      _memoryCache[cacheKey] = cached;
      return cached;
    }
    final pending = _pending[cacheKey];
    if (pending != null) return pending;

    final task = _enqueueExtraction(path);
    _pending[cacheKey] = task;
    try {
      final result = await task;
      if (result != null) {
        _memoryCache[cacheKey] = result;
        if (_memoryCache.length > _maxCacheEntries) {
          _memoryCache.remove(_memoryCache.keys.first);
        }
      }
      return result;
    } finally {
      _pending.remove(cacheKey);
    }
  }

  Future<Uint8List?> _enqueueExtraction(String path) {
    final task = _extractQueue.then((_) => _extractIcon(path));
    _extractQueue = task.then<void>((_) {}, onError: (_, _) {});
    return task;
  }

  Future<Uint8List?> _extractIcon(String path) async {
    if (path.toLowerCase().endsWith('.png')) {
      try {
        final bytes = await File(path).readAsBytes();
        if (_isPng(bytes)) return bytes;
      } catch (_) {
        // 文件不可读时继续尝试 Shell 图标提取。
      }
    }

    try {
      final result = await _channel.invokeMethod<Uint8List>(
        'getFileIcon',
        <String, dynamic>{'path': path},
      );
      return result;
    } on MissingPluginException {
      // 通道未注册（如 Runner 未包含此实现）
      return null;
    } on PlatformException {
      // C++ 端返回 ICON_NOT_FOUND / INVALID_ARGUMENT 等
      return null;
    } catch (_) {
      return null;
    }
  }

  bool _isPng(Uint8List bytes) {
    const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    if (bytes.length < signature.length) return false;
    for (var index = 0; index < signature.length; index++) {
      if (bytes[index] != signature[index]) return false;
    }
    return true;
  }
}
