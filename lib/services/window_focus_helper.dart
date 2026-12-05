import 'package:window_manager/window_manager.dart';

/// 显示主窗口并确保其真正获得键盘焦点。
///
/// window_manager 0.4.3 在 Windows 上的已知问题：
/// - `Show()` 内部用 `ShowWindowAsync(SW_SHOW)`（异步投递），紧跟其后的
///   `focus()`（`SetForegroundWindow`）可能抢在窗口真正显示之前执行而失败；
/// - 刚启动的应用占用前台时，Windows 前台锁会让后台进程的
///   `SetForegroundWindow` 静默失败，导致窗口“可见但未激活”，
///   收不到任何键盘输入（搜索框方向键 / Enter 全部失效）。
///
/// 此函数先轮询等待窗口真正可见，再循环调用 `focus()` 直到
/// `isFocused()` 为 true，最大程度保证弹出后立即可用。
Future<void> showAndFocusWindow() async {
  await windowManager.show();

  // 等待窗口真正可见（ShowWindowAsync 是异步的）
  for (var i = 0; i < 10; i++) {
    if (await windowManager.isVisible()) break;
    await Future.delayed(const Duration(milliseconds: 20));
  }

  // 重试抢焦点：前台锁 / 激活时序导致 SetForegroundWindow 偶发失败
  for (var i = 0; i < 5; i++) {
    await windowManager.focus();
    if (await windowManager.isFocused()) return;
    await Future.delayed(const Duration(milliseconds: 40));
  }
}
