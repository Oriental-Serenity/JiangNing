import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/search_item.dart';
import 'providers/app_search_provider.dart';

/// 应用启动与最近使用记录服务（单例）
/// 职责：启动应用、维护最近使用列表并持久化
/// 最近使用支持通用 SearchItem（应用、笔记等）
/// 应用扫描与搜索已迁移至 AppSearchProvider
class AppLauncherService {
  AppLauncherService._();
  static final AppLauncherService instance = AppLauncherService._();

  static const String _recentKey = 'recent_opened_apps';
  static const int _maxRecent = 64;

  List<SearchItem> _recentApps = [];
  SharedPreferences? _prefs;
  bool _initialized = false;

  /// 初始化：加载持久化的最近使用记录
  Future<void> init() async {
    if (_initialized) return;
    _prefs = await SharedPreferences.getInstance();
    await _loadRecent();
    _initialized = true;
  }

  /// 启动应用并记录到最近使用
  Future<void> launch(SearchItem app) async {
    final lnk = app.lnkPath;
    if (lnk == null || lnk.isEmpty) return;
    try {
      if (lnk.startsWith(r'shell:AppsFolder\')) {
        await Process.start('explorer.exe', [lnk]);
      } else {
        await Process.start('cmd', ['/c', 'start', '', lnk], runInShell: true);
      }
      await _addToRecent(app);
    } catch (e) {
      debugPrint('启动应用失败: $e');
    }
  }

  /// 公开：添加任意 SearchItem 到最近使用（应用、笔记等）
  Future<void> addToRecent(SearchItem item) async {
    await _addToRecent(item);
  }

  /// 添加到最近使用（去重、置顶、限长、持久化）
  Future<void> _addToRecent(SearchItem app) async {
    _recentApps.removeWhere((a) => a.id == app.id);
    _recentApps.insert(0, app);
    if (_recentApps.length > _maxRecent) {
      _recentApps = _recentApps.sublist(0, _maxRecent);
    }
    await _saveRecent();
  }

  /// 加载最近使用记录（兼容旧格式：仅 name + lnkPath）
  Future<void> _loadRecent() async {
    final raw = _prefs?.getStringList(_recentKey) ?? [];
    final loaded = <SearchItem>[];
    for (final jsonStr in raw) {
      try {
        final map = jsonDecode(jsonStr) as Map<String, dynamic>;

        // 新版格式：包含 category 字段，直接恢复通用 SearchItem
        if (map.containsKey('category')) {
          final item = _decodeSearchItem(map);
          if (item != null) {
            loaded.add(item);
            continue;
          }
        }

        // 旧版格式：仅 name + lnkPath，从应用索引查找
        final name = map['name'] as String;
        final lnkPath = map['lnkPath'] as String? ?? '';
        final found = AppSearchProvider.instance.findByName(name);
        if (found != null) {
          loaded.add(found);
        } else {
          loaded.add(
            SearchItem(
              id: 'app:$name',
              title: name,
              subtitle: lnkPath,
              category: SearchCategory.app,
              lnkPath: lnkPath,
            ),
          );
        }
      } catch (_) {
        // 忽略损坏的记录
      }
    }
    _recentApps = loaded;
  }

  /// 从 JSON 恢复通用 SearchItem（新版格式）
  SearchItem? _decodeSearchItem(Map<String, dynamic> map) {
    final id = map['id'] as String?;
    final title = map['title'] as String?;
    final categoryStr = map['category'] as String?;
    if (id == null || title == null || categoryStr == null) return null;

    final category = SearchCategory.values.firstWhere(
      (c) => c.name == categoryStr,
      orElse: () => SearchCategory.app,
    );

    final iconBgValue = map['iconBg'] as int?;
    return SearchItem(
      id: id,
      title: title,
      subtitle: map['subtitle'] as String? ?? '',
      category: category,
      iconBg: iconBgValue != null ? Color(iconBgValue) : null,
      target: map['target'] as String?,
      lnkPath: map['lnkPath'] as String?,
      iconPath: map['iconPath'] as String?,
      metadata: map['metadata'] as Map<String, dynamic>?,
    );
  }

  /// 保存最近使用记录（新版通用格式，包含 category 等完整信息）
  Future<void> _saveRecent() async {
    final raw = _recentApps.map((item) {
      return jsonEncode({
        'id': item.id,
        'category': item.category.name,
        'title': item.title,
        'subtitle': item.subtitle,
        'iconBg': item.iconBg?.toARGB32(),
        'target': item.target,
        'lnkPath': item.lnkPath,
        'iconPath': item.iconPath,
        'metadata': item.metadata,
      });
    }).toList();
    await _prefs?.setStringList(_recentKey, raw);
  }

  /// 最近使用的应用列表（不可修改）
  List<SearchItem> get recentApps => List.unmodifiable(_recentApps);

  /// 判断应用是否在最近使用中（用于搜索加权）
  bool isRecent(SearchItem item) {
    return _recentApps.any((a) => a.id == item.id);
  }

  /// 获取最近使用排名（0 为最近，-1 为不在列表中）
  int recentRank(SearchItem item) {
    for (var i = 0; i < _recentApps.length; i++) {
      if (_recentApps[i].id == item.id) return i;
    }
    return -1;
  }

  /// 从最近使用中移除单个应用
  Future<void> removeRecent(SearchItem app) async {
    _recentApps.removeWhere((a) => a.id == app.id);
    await _saveRecent();
  }

  /// 清除全部最近使用记录
  Future<void> clearRecent() async {
    _recentApps.clear();
    await _saveRecent();
  }
}
