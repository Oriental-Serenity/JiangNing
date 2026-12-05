import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 效率中心主页 Tab 配置
class DashboardTabConfig {
  final String id;
  final String label;
  final IconData icon;
  final Color color;
  bool visible;

  DashboardTabConfig({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
    this.visible = true,
  });

  Map<String, dynamic> toJson() => {'id': id, 'visible': visible};

  factory DashboardTabConfig.fromJson(Map<String, dynamic> json) =>
      DashboardTabConfig(
        id: json['id'] as String,
        label: '',
        icon: Icons.circle,
        color: Colors.grey,
        visible: json['visible'] as bool? ?? true,
      );
}

/// 效率中心设置服务：主页 Tab 开关 + 排序持久化
class DashboardSettingsService extends ChangeNotifier {
  DashboardSettingsService._();
  static final DashboardSettingsService instance = DashboardSettingsService._();

  static const String _storageKey = 'dashboard_tab_settings';

  /// 默认 Tab 配置（顺序即默认排序）
  final List<DashboardTabConfig> _tabs = [
    DashboardTabConfig(
      id: 'task',
      label: '待办任务',
      icon: Icons.check_circle_outline,
      color: const Color(0xFF4A6CF7),
    ),
    DashboardTabConfig(
      id: 'exercise',
      label: '定时休息',
      icon: Icons.free_breakfast,
      color: const Color(0xFF2ECC71),
    ),
    DashboardTabConfig(
      id: 'note',
      label: '笔记备忘',
      icon: Icons.notes,
      color: const Color(0xFF9B59B6),
    ),
    DashboardTabConfig(
      id: 'usage',
      label: '使用记录',
      icon: Icons.bar_chart,
      color: const Color(0xFF4ECDC4),
    ),
  ];

  bool _initialized = false;

  /// 所有 Tab（按当前排序）
  List<DashboardTabConfig> get tabs => List.unmodifiable(_tabs);

  /// 可见的 Tab（按当前排序）
  List<DashboardTabConfig> get visibleTabs =>
      _tabs.where((t) => t.visible).toList();

  Future<void> init() async {
    if (_initialized) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        final saved = list
            .map((e) => DashboardTabConfig.fromJson(e as Map<String, dynamic>))
            .toList();
        // 按保存的顺序和可见性恢复
        final ordered = <DashboardTabConfig>[];
        for (final s in saved) {
          final match = _tabs.firstWhere(
            (t) => t.id == s.id,
            orElse: () => DashboardTabConfig(
              id: '',
              label: '',
              icon: Icons.circle,
              color: Colors.grey,
            ),
          );
          if (match.id.isNotEmpty) {
            match.visible = s.visible;
            ordered.add(match);
          }
        }
        // 补充新增的 Tab（放在末尾）
        for (final t in _tabs) {
          if (!ordered.any((o) => o.id == t.id)) {
            ordered.add(t);
          }
        }
        _tabs
          ..clear()
          ..addAll(ordered);
      } catch (_) {
        // 解析失败保持默认
      }
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final data = _tabs.map((t) => t.toJson()).toList();
    await prefs.setString(_storageKey, jsonEncode(data));
  }

  /// 切换 Tab 显示/隐藏
  Future<void> toggleVisibility(String id) async {
    final idx = _tabs.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    _tabs[idx].visible = !_tabs[idx].visible;
    await _save();
    notifyListeners();
  }

  /// 移动 Tab 排序（from -> to）
  Future<void> move(int from, int to) async {
    if (from < 0 || from >= _tabs.length || to < 0 || to >= _tabs.length) {
      return;
    }
    if (from == to) return;
    final tab = _tabs.removeAt(from);
    _tabs.insert(to, tab);
    await _save();
    notifyListeners();
  }

  /// 重置为默认
  Future<void> reset() async {
    final defaults = [
      DashboardTabConfig(
        id: 'task',
        label: '待办任务',
        icon: Icons.check_circle_outline,
        color: const Color(0xFF4A6CF7),
      ),
      DashboardTabConfig(
        id: 'exercise',
        label: '定时休息',
        icon: Icons.free_breakfast,
        color: const Color(0xFF2ECC71),
      ),
      DashboardTabConfig(
        id: 'note',
        label: '笔记备忘',
        icon: Icons.notes,
        color: const Color(0xFF9B59B6),
      ),
      DashboardTabConfig(
        id: 'usage',
        label: '使用记录',
        icon: Icons.bar_chart,
        color: const Color(0xFF4ECDC4),
      ),
    ];
    _tabs
      ..clear()
      ..addAll(defaults);
    await _save();
    notifyListeners();
  }

  /// 从存储重新加载（导入/清除后刷新）
  Future<void> reload() async {
    _initialized = false;
    await init();
  }
}
