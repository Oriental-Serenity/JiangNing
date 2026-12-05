import 'dart:io';
import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

/// 开机自启服务 - 通过 Windows 注册表 Run 键管理
class StartupService {
  StartupService._();
  static final StartupService instance = StartupService._();

  static const String _regKey =
      'Software\\Microsoft\\Windows\\CurrentVersion\\Run';
  static const String _appName = 'ApexFast';
  static const String _taskName = 'ApexFast Startup';
  static const String startupArgument = '--startup';

  /// 获取当前应用 exe 路径
  String get _exePath => Platform.resolvedExecutable;

  /// 检查是否已开机自启：真正读出值并判断非空，而不是只查大小。
  bool get isEnabled {
    final phkResult = calloc<IntPtr>();
    final lpSubKey = TEXT(_regKey);
    try {
      final openResult = RegOpenKeyEx(
        HKEY_CURRENT_USER,
        lpSubKey,
        0,
        KEY_READ,
        phkResult,
      );
      if (openResult != ERROR_SUCCESS) return false;

      final hKey = phkResult.value;
      final lpValueName = TEXT(_appName);
      final lpcbData = calloc<Uint32>();
      final lpType = calloc<Uint32>();
      try {
        // 先查所需缓冲区大小
        final querySize = RegQueryValueEx(
          hKey,
          lpValueName,
          nullptr,
          lpType,
          nullptr,
          lpcbData,
        );
        if (querySize != ERROR_SUCCESS || lpcbData.value == 0) return false;

        // 真正读一次值，避免只查大小在边界情况下误判
        final buf = calloc<Uint8>(lpcbData.value);
        try {
          final readResult = RegQueryValueEx(
            hKey,
            lpValueName,
            nullptr,
            nullptr,
            buf,
            lpcbData,
          );
          if (readResult != ERROR_SUCCESS) return false;
          // 解析实际字符串，避免残留空值或异常类型被误判为已启用。
          final value = buf.cast<Utf16>().toDartString();
          return value.trim().isNotEmpty;
        } finally {
          calloc.free(buf);
        }
      } finally {
        calloc.free(lpValueName);
        calloc.free(lpcbData);
        calloc.free(lpType);
        RegCloseKey(hKey);
      }
    } catch (_) {
      return false;
    } finally {
      calloc.free(lpSubKey);
      calloc.free(phkResult);
    }
  }

  /// 启用/禁用开机自启。返回是否成功（成功后调用方应以此为准更新状态，
  /// 不要再用 isEnabled 二次确认，避免读写时序导致状态卡死）。
  Future<bool> setEnabled(bool enabled) async {
    final taskResult = await _setScheduledTask(enabled);
    final phkResult = calloc<IntPtr>();
    final lpSubKey = TEXT(_regKey);
    try {
      final openResult = RegOpenKeyEx(
        HKEY_CURRENT_USER,
        lpSubKey,
        0,
        KEY_SET_VALUE,
        phkResult,
      );
      if (openResult != ERROR_SUCCESS) return taskResult;

      final hKey = phkResult.value;
      final lpValueName = TEXT(_appName);
      try {
        if (enabled) {
          // 标记启动来源，应用可据此以后台/托盘模式启动。
          final exePath = '"$_exePath" $startupArgument';
          final lpData = exePath.toNativeUtf16();
          try {
            final result = RegSetValueEx(
              hKey,
              lpValueName,
              0,
              REG_SZ,
              lpData.cast<Uint8>(),
              (exePath.length + 1) * 2,
            );
            // 计划任务负责绕过登录阶段的 UAC 限制，注册表项作为旧版本回退。
            return result == ERROR_SUCCESS && taskResult;
          } finally {
            calloc.free(lpData);
          }
        } else {
          final result = RegDeleteValue(hKey, lpValueName);
          // 值本来就不存在也算禁用成功
          return (result == ERROR_SUCCESS || result == ERROR_FILE_NOT_FOUND) &&
              taskResult;
        }
      } finally {
        calloc.free(lpValueName);
        RegCloseKey(hKey);
      }
    } catch (_) {
      return false;
    } finally {
      calloc.free(lpSubKey);
      calloc.free(phkResult);
    }
  }

  /// requireAdministrator 程序无法可靠地通过 Run 项在登录时静默提权。
  /// 计划任务以最高权限触发，避免“注册成功但未启动”的常见问题。
  Future<bool> _setScheduledTask(bool enabled) async {
    try {
      if (!enabled) {
        final result = await Process.run('schtasks.exe', [
          '/Delete',
          '/TN',
          _taskName,
          '/F',
        ]);
        return result.exitCode == 0 || result.exitCode == 1;
      }
      final taskCommand = '"$_exePath" $startupArgument';
      final result = await Process.run('schtasks.exe', [
        '/Create',
        '/TN',
        _taskName,
        '/TR',
        taskCommand,
        '/SC',
        'ONLOGON',
        '/RL',
        'HIGHEST',
        '/F',
      ]);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }
}
