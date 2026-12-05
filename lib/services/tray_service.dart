import 'dart:io';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'package:tray_manager/tray_manager.dart';

import '../navigator_key.dart';
import '../pages/settings_page.dart';
import '../pages/home_page.dart';
import 'window_focus_helper.dart';

/// 系统托盘服务
/// - 左键点击：显示/隐藏主窗口
/// - 右键菜单：显示、设置、退出
/// - 关闭窗口：最小化到托盘
class TrayService with TrayListener, WindowListener {
  TrayService._();
  static final TrayService instance = TrayService._();

  bool _initialized = false;
  bool _quitting = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    // 设置托盘图标
    // 托盘用应用图标
    await trayManager.setIcon('assets/app_icon.ico');
    await trayManager.setToolTip('ApexFast');

    // 设置右键菜单
    final menu = Menu(
      items: [
        MenuItem(label: '显示主窗口', onClick: (_) => _showWindow()),
        MenuItem(label: '设置', onClick: (_) => _openSettings()),
        MenuItem.separator(),
        MenuItem(
          label: '退出',
          onClick: (_) {
            // 先让托盘菜单回调返回，避免在 Windows 菜单消息处理中销毁托盘。
            Future<void>.delayed(Duration.zero, _quit);
          },
        ),
      ],
    );
    await trayManager.setContextMenu(menu);

    // 监听托盘事件
    trayManager.addListener(this);
    // 监听窗口事件（关闭时最小化到托盘）
    windowManager.addListener(this);
    await windowManager.setPreventClose(true);
  }

  Future<void> setEnabled(bool enabled) async {
    if (enabled) {
      await init();
      return;
    }
    if (!_initialized) return;
    trayManager.removeListener(this);
    windowManager.removeListener(this);
    await windowManager.setPreventClose(false);
    await trayManager.destroy();
    _initialized = false;
  }

  Future<void> dispose() async {
    trayManager.removeListener(this);
    windowManager.removeListener(this);
    if (_initialized) {
      await windowManager.setPreventClose(false);
      await trayManager.destroy();
      _initialized = false;
    }
  }

  // === TrayListener ===

  @override
  void onTrayIconMouseDown() {
    _toggleWindow();
  }

  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  // === WindowListener ===

  @override
  void onWindowClose() async {
    final isPreventClose = await windowManager.isPreventClose();
    if (isPreventClose) {
      await windowManager.hide();
    }
  }

  // === 内部方法 ===

  Future<void> _toggleWindow() async {
    final visible = await windowManager.isVisible();
    if (visible) {
      await windowManager.hide();
    } else {
      await _showWindow();
    }
  }

  Future<void> _showWindow() async {
    await showAndFocusWindow();
    // 窗口激活后主动把焦点交回搜索框，避免因焦点事件时序导致键盘失效
    HomePage.requestSearchFocus();
  }

  void _openSettings() {
    _showWindow();
    appNavigatorKey.currentState?.push(
      MaterialPageRoute(builder: (_) => const SettingsPage()),
    );
  }

  Future<void> _quit() async {
    if (_quitting) return;
    _quitting = true;

    trayManager.removeListener(this);
    windowManager.removeListener(this);
    _initialized = false;

    try {
      await trayManager.destroy().timeout(const Duration(milliseconds: 400));
    } catch (_) {
      // 即使插件清理超时，进程退出后 Windows 也会回收托盘图标。
    }
    try {
      await windowManager
          .setPreventClose(false)
          .timeout(const Duration(milliseconds: 200));
      await windowManager.hide().timeout(const Duration(milliseconds: 200));
    } catch (_) {
      // 窗口清理失败不能阻塞退出。
    }

    exit(0);
  }
}
