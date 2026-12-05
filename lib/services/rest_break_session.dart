import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import 'app_settings_service.dart';
import 'rest_break_sound_service.dart';

enum RestBreakPhase { idle, entering, active, exiting }

/// 串行管理休息模式涉及的原生窗口状态，避免页面生命周期与窗口操作竞态。
class RestBreakSession {
  RestBreakSession._();

  static final RestBreakSession instance = RestBreakSession._();
  static const MethodChannel _windowChannel = MethodChannel('window_manager');

  RestBreakPhase _phase = RestBreakPhase.idle;
  Future<void>? _enterTask;
  bool? _savedAlwaysOnTop;
  bool? _savedFullScreen;
  bool _hotKeySuspended = false;

  RestBreakPhase get phase => _phase;
  bool get isActive => _phase != RestBreakPhase.idle;

  Future<void> enter() {
    if (_phase == RestBreakPhase.active) return Future.value();
    if (_phase == RestBreakPhase.entering) return _enterTask!;
    if (_phase == RestBreakPhase.exiting) return Future.value();

    _phase = RestBreakPhase.entering;
    final task = _enter();
    _enterTask = task;
    return task;
  }

  Future<void> _enter() async {
    // 进入流程一开始立即反馈，不等待窗口切换和聚焦完成。
    RestBreakSoundService.instance.play();
    try {
      await _suspendHotKey();
      _savedAlwaysOnTop = await windowManager.isAlwaysOnTop();
      _savedFullScreen = await windowManager.isFullScreen();

      if (_savedFullScreen == false) {
        await _setFullScreen(true);
      }
      await windowManager.setAlwaysOnTop(true);
      await windowManager.show();
      await windowManager.focus();
    } catch (error, stackTrace) {
      debugPrint('进入休息模式失败: $error\n$stackTrace');
    } finally {
      if (_phase == RestBreakPhase.entering) {
        _phase = RestBreakPhase.active;
      }
    }
  }

  Future<void> exit({bool hideAfterRestore = false}) async {
    if (_phase == RestBreakPhase.idle || _phase == RestBreakPhase.exiting) {
      return;
    }

    // 退出请求一到达就反馈，即使进入流程仍在收尾也不等待它。
    RestBreakSoundService.instance.play();

    final enterTask = _enterTask;
    if (_phase == RestBreakPhase.entering && enterTask != null) {
      await enterTask;
    }
    if (_phase == RestBreakPhase.idle) return;

    _phase = RestBreakPhase.exiting;
    try {
      try {
        if (_savedAlwaysOnTop != null) {
          await windowManager.setAlwaysOnTop(_savedAlwaysOnTop!);
        }
        if (_savedFullScreen == false) {
          await _setFullScreen(false);
        }
        await windowManager.setBackgroundColor(Colors.transparent);
      } catch (error, stackTrace) {
        debugPrint('恢复休息前窗口状态失败: $error\n$stackTrace');
      }

      if (hideAfterRestore) {
        await windowManager.hide();
      } else {
        await windowManager.show();
        await windowManager.focus();
      }
    } catch (error, stackTrace) {
      debugPrint('更新休息后窗口可见性失败: $error\n$stackTrace');
    } finally {
      await _resumeHotKey();
      _reset();
    }
  }

  Future<void> _setFullScreen(bool value) async {
    if (Platform.isWindows) {
      // window_manager 0.4.3 的 Dart 包装会额外触发两次未等待的 setSize，
      // 直接调用原生方法可避免退出时白屏和窗口尺寸竞态。
      await _windowChannel.invokeMethod<void>(
        'setFullScreen',
        <String, dynamic>{'isFullScreen': value},
      );
    } else {
      await windowManager.setFullScreen(value);
    }
  }

  Future<void> _suspendHotKey() async {
    try {
      await AppSettingsService.instance.suspendToggleHotKey();
      _hotKeySuspended = true;
    } catch (error) {
      debugPrint('挂起休息模式热键失败: $error');
    }
  }

  Future<void> _resumeHotKey() async {
    if (!_hotKeySuspended) return;
    try {
      await AppSettingsService.instance.resumeToggleHotKey();
    } catch (error) {
      debugPrint('恢复休息模式热键失败: $error');
    }
  }

  void _reset() {
    _phase = RestBreakPhase.idle;
    _enterTask = null;
    _savedAlwaysOnTop = null;
    _savedFullScreen = null;
    _hotKeySuspended = false;
  }
}
