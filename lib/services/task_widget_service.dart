import 'dart:io';
import 'package:flutter/services.dart';

/// Android 待办小部件桥接。
///
/// 设计要点：
/// - [refresh] 合并高频调用（多次连续调用只触发一次原生刷新），避免任务增删改时反复 binder 跨进程；
/// - 原生端 `refresh` 一次完成 RemoteViews 重建 + adapter 数据变更通知，不再需要三发广播+延时。
class TaskWidgetService {
  static const _channel = MethodChannel('apexfast/widget');
  /// 直接刷新所有已添加的小部件实例。
  static Future<void> refresh() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('refresh');
    } catch (_) {}
  }

  static Future<void> setAlpha(int value) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('setAlpha', {'value': value});
      await refresh();
    } catch (_) {}
  }

  static Future<void> setFilter(String view, int? groupId) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('setWidgetFilter', {
        'view': view,
        'groupId': groupId,
      });
      await refresh();
    } catch (_) {}
  }

  static Future<int> getAlpha() async {
    if (!Platform.isAndroid) return 90;
    try {
      return await _channel.invokeMethod<int>('getAlpha') ?? 65;
    } catch (_) {
      return 65;
    }
  }

  static Future<bool> pinWidget() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('pinWidget') ?? false;
    } catch (_) {
      return false;
    }
  }
}
