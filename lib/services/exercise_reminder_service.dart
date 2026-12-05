import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import '../pages/rest_break_page.dart';
import '../navigator_key.dart';
import 'background_timer_service.dart';

/// 定时休息（锻炼提醒）服务
class ExerciseReminderService extends ChangeNotifier {
  ExerciseReminderService._();
  static final ExerciseReminderService instance = ExerciseReminderService._();

  static const String _settingsKey = 'exercise_reminder_settings';
  static const String _stateKey = 'exercise_reminder_state';

  // 设置
  bool _enabled = true;
  int _intervalMinutes = 45;
  int _breakDurationSeconds = 300; // 休息时长，默认5分钟

  // 状态
  DateTime? _lastTrigger;
  DateTime? _snoozedUntil;
  int _tickCounter = 0;
  bool _breakWindowOpen = false;

  /// 倒计时秒数细粒度监听（每秒更新，仅驱动数字显示，避免整树重建）
  final ValueNotifier<int> countdownSeconds = ValueNotifier<int>(-1);

  bool get enabled => _enabled;
  int get intervalMinutes => _intervalMinutes;
  int get breakDurationSeconds => _breakDurationSeconds;
  bool get breakWindowOpen => _breakWindowOpen;

  /// 刷新倒计时 ValueNotifier（设置变化 / 每秒 tick 时调用）
  void _refreshCountdown() {
    countdownSeconds.value = secondsUntilNext;
  }

  /// 距离下次提醒的秒数（用于 UI 显示）
  int get secondsUntilNext {
    if (!_enabled || _lastTrigger == null) return -1;
    if (_snoozedUntil != null) {
      final snoozeSeconds = _snoozedUntil!.difference(DateTime.now()).inSeconds;
      return snoozeSeconds > 0 ? snoozeSeconds : 0;
    }
    final next = _lastTrigger!.add(Duration(minutes: _intervalMinutes));
    final diff = next.difference(DateTime.now()).inSeconds;
    return diff > 0 ? diff : 0;
  }

  String get nextReminderText {
    final secs = secondsUntilNext;
    if (secs < 0) return '未启用';
    if (secs == 0) return '即将提醒';
    final m = secs ~/ 60;
    final s = secs % 60;
    if (m > 0) return '$m分${s.toString().padLeft(2, '0')}秒后';
    return '$s秒后';
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_settingsKey);
    if (jsonStr != null) {
      try {
        final map = jsonDecode(jsonStr) as Map<String, dynamic>;
        _enabled = map['enabled'] ?? true;
        _intervalMinutes = map['intervalMinutes'] ?? 45;
        _breakDurationSeconds = map['breakDurationSeconds'] ?? 300;
      } catch (_) {}
    }

    // 恢复运行时状态（持久化计时，软件重启后继续计时）
    final stateStr = prefs.getString(_stateKey);
    if (stateStr != null) {
      try {
        final stateMap = jsonDecode(stateStr) as Map<String, dynamic>;
        final lastTriggerStr = stateMap['lastTrigger'];
        if (lastTriggerStr != null) {
          _lastTrigger = DateTime.tryParse(lastTriggerStr);
        }
        final snoozedUntilStr = stateMap['snoozedUntil'];
        if (snoozedUntilStr != null) {
          _snoozedUntil = DateTime.tryParse(snoozedUntilStr);
        }
      } catch (_) {}
    }

    BackgroundTimerService.instance.addTickListener(_onTick);
    _refreshCountdown();
    notifyListeners();
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _settingsKey,
      jsonEncode({
        'enabled': _enabled,
        'intervalMinutes': _intervalMinutes,
        'breakDurationSeconds': _breakDurationSeconds,
      }),
    );
  }

  /// 持久化运行时状态（上次触发时间）
  Future<void> _saveState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _stateKey,
      jsonEncode({
        'lastTrigger': _lastTrigger?.toIso8601String(),
        'snoozedUntil': _snoozedUntil?.toIso8601String(),
      }),
    );
  }

  // ==================== 设置操作 ====================

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    if (value) {
      _lastTrigger = DateTime.now();
      _saveState();
    } else {
      _snoozedUntil = null;
      _saveState();
    }
    await _saveSettings();
    _refreshCountdown();
    notifyListeners();
  }

  Future<void> setIntervalMinutes(int minutes) async {
    _intervalMinutes = minutes.clamp(1, 180);
    _lastTrigger = DateTime.now();
    _saveState();
    await _saveSettings();
    _refreshCountdown();
    notifyListeners();
  }

  Future<void> setBreakDurationSeconds(int seconds) async {
    _breakDurationSeconds = seconds.clamp(60, 1800);
    await _saveSettings();
    notifyListeners();
  }

  // ==================== 计时核心 ====================

  void _onTick() {
    _tickCounter++;
    // 每秒仅刷新倒计时 ValueNotifier，不触发整棵 widget 树重建
    _refreshCountdown();
    if (!_enabled) return;
    if (_breakWindowOpen) return; // 休息窗口已打开时不再触发

    // 延迟休息按秒检查，到期后立即重新打开休息页。
    if (_snoozedUntil != null) {
      if (DateTime.now().isBefore(_snoozedUntil!)) return;
      _snoozedUntil = null;
      _lastTrigger = DateTime.now();
      _saveState();
      _showReminder(showMainWindow: true);
      return;
    }

    // 普通周期提醒每10秒检查一次，减少计算量。
    if (_tickCounter % 10 != 0) return;

    if (_lastTrigger == null) {
      _lastTrigger = DateTime.now();
      _saveState();
      return;
    }

    final elapsed = DateTime.now().difference(_lastTrigger!).inMinutes;
    if (elapsed >= _intervalMinutes) {
      _lastTrigger = DateTime.now();
      _saveState();
      _showReminder(showMainWindow: true);
    }
  }

  /// 打开全屏休息页面（主窗口路由跳转）
  Future<void> _showReminder({bool showMainWindow = false}) async {
    if (_breakWindowOpen) return;
    _breakWindowOpen = true;
    _refreshCountdown();
    notifyListeners();
    try {
      if (showMainWindow) {
        // 自动提醒可能发生在主窗口隐藏时，先让主窗口完成显示，再推送休息页。
        await windowManager.show();
        await windowManager.focus();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      final context = appNavigatorKey.currentContext;
      if (context == null) {
        _breakWindowOpen = false;
        _refreshCountdown();
        notifyListeners();
        return;
      }
      final snoozeMinutes = await Navigator.of(context).push<int>(
        PageRouteBuilder<int>(
          pageBuilder: (_, _, _) =>
              RestBreakPage(durationSeconds: _breakDurationSeconds),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
      if (snoozeMinutes != null) {
        _snoozedUntil = DateTime.now().add(Duration(minutes: snoozeMinutes));
        await _saveState();
        _refreshCountdown();
      }
    } catch (error, stackTrace) {
      debugPrint('打开休息页面失败: $error\n$stackTrace');
    } finally {
      _breakWindowOpen = false;
      _refreshCountdown();
      notifyListeners();
    }
  }

  /// 手动触发休息（测试用 / 立即休息）
  Future<void> startBreakNow() async {
    if (_breakWindowOpen) return;
    _snoozedUntil = null;
    _lastTrigger = DateTime.now();
    _saveState();
    _refreshCountdown();
    await _showReminder();
  }

  @override
  void dispose() {
    BackgroundTimerService.instance.removeTickListener(_onTick);
    super.dispose();
  }
}
