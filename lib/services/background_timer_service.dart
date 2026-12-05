import 'dart:async';

import 'package:flutter/material.dart';

/// 后台统一计时器 - 全局单例，一个秒级 Timer 驱动所有需要定时的服务
/// 避免各 Service 各自开 Timer 造成资源浪费
class BackgroundTimerService {
  BackgroundTimerService._();
  static final BackgroundTimerService instance = BackgroundTimerService._();

  Timer? _timer;
  final List<VoidCallback> _tickListeners = [];
  bool _running = false;

  bool get isRunning => _running;

  /// 启动全局秒级计时器
  void start() {
    if (_running) return;
    _running = true;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _dispatchTick());
  }

  /// 停止计时器
  void stop() {
    _timer?.cancel();
    _timer = null;
    _running = false;
  }

  /// 注册秒级回调
  void addTickListener(VoidCallback callback) {
    if (!_tickListeners.contains(callback)) {
      _tickListeners.add(callback);
    }
  }

  /// 注销秒级回调
  void removeTickListener(VoidCallback callback) {
    _tickListeners.remove(callback);
  }

  void _dispatchTick() {
    // 拷贝列表避免回调中修改列表导致并发问题
    final listeners = List<VoidCallback>.from(_tickListeners);
    for (final cb in listeners) {
      cb();
    }
  }
}
