import 'dart:async';
import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';
import 'package:win32/win32.dart';

/// 后台粘贴服务
/// 将内容粘贴到之前聚焦的窗口输入框（模拟 Ctrl+V）
class BackgroundPasteService {
  BackgroundPasteService._();
  static final BackgroundPasteService instance = BackgroundPasteService._();

  static const int _vkControl = 0x11;
  static const int _vkV = 0x56;
  static const int _inputKeyboard = 1;
  static const int _keyeventfKeyup = 0x0002;

  /// 复制文本到剪贴板并粘贴到前台窗口（模拟 Ctrl+V）
  /// 流程：写剪贴板 → 隐藏主窗口 → 等待焦点回到前台应用 → 发送 Ctrl+V
  Future<void> copyAndPaste(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    await windowManager.hide();
    // 等待焦点从主窗口转移到之前的前台应用
    await Future.delayed(const Duration(milliseconds: 150));
    _simulateCtrlV();
  }

  /// 后台粘贴文本到之前聚焦的窗口
  /// [text] 要粘贴的文本
  /// [hideWindow] 粘贴前是否隐藏当前窗口（默认 true）
  Future<void> pasteText(String text, {bool hideWindow = true}) async {
    // 1. 写入剪贴板
    await Clipboard.setData(ClipboardData(text: text));

    // 2. 隐藏窗口（让之前的窗口重新获焦）
    if (hideWindow) {
      // 延迟到下一轮事件循环，确保剪贴板写入完成
      await Future.delayed(const Duration(milliseconds: 50));
    }

    // 3. 等待焦点恢复
    await Future.delayed(const Duration(milliseconds: 150));

    // 4. 模拟 Ctrl+V
    _simulateCtrlV();
  }

  /// 粘贴当前剪贴板内容到前台窗口（剪贴板已写入图片/文本）
  Future<void> pasteCurrent({bool hideWindow = true}) async {
    if (hideWindow) {
      await windowManager.hide();
      await Future.delayed(const Duration(milliseconds: 200));
    }
    _simulateCtrlV();
  }

  /// 模拟 Ctrl+V 按键
  void _simulateCtrlV() {
    final inputs = calloc<INPUT>(4);

    // Ctrl down
    inputs[0]
      ..type = _inputKeyboard
      ..ki.wVk = _vkControl
      ..ki.wScan = 0
      ..ki.dwFlags = 0
      ..ki.time = 0
      ..ki.dwExtraInfo = 0;

    // V down
    inputs[1]
      ..type = _inputKeyboard
      ..ki.wVk = _vkV
      ..ki.wScan = 0
      ..ki.dwFlags = 0
      ..ki.time = 0
      ..ki.dwExtraInfo = 0;

    // V up
    inputs[2]
      ..type = _inputKeyboard
      ..ki.wVk = _vkV
      ..ki.wScan = 0
      ..ki.dwFlags = _keyeventfKeyup
      ..ki.time = 0
      ..ki.dwExtraInfo = 0;

    // Ctrl up
    inputs[3]
      ..type = _inputKeyboard
      ..ki.wVk = _vkControl
      ..ki.wScan = 0
      ..ki.dwFlags = _keyeventfKeyup
      ..ki.time = 0
      ..ki.dwExtraInfo = 0;

    SendInput(4, inputs, sizeOf<INPUT>());
    calloc.free(inputs);
  }
}
