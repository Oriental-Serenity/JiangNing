import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 搜索来源配置与持久化。
class SearchSettingsService extends ChangeNotifier {
  SearchSettingsService._();
  static final SearchSettingsService instance = SearchSettingsService._();

  static const String _enabledSourcesKey = 'search_enabled_sources';
  static const String _engineKey = 'web_search_engine';
  static const String _browserKey = 'web_search_browser';
  static const Set<String> defaultSources = {
    'app',
    'setting',
    'folder',
    'command',
    'note',
    'web',
    'task',
  };

  Set<String> _enabledSources = {...defaultSources};
  String _searchEngine = 'baidu';
  String _browserMode = 'system';

  String get searchEngine => _searchEngine;
  String get browserMode => _browserMode;

  Set<String> get enabledSources => Set.unmodifiable(_enabledSources);

  bool isEnabled(String sourceId) => _enabledSources.contains(sourceId);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_enabledSourcesKey);
    _enabledSources = saved == null
        ? {...defaultSources}
        : saved.where(defaultSources.contains).toSet();
    _searchEngine = prefs.getString(_engineKey) ?? 'baidu';
    _browserMode = prefs.getString(_browserKey) ?? 'system';
    notifyListeners();
  }

  Future<void> setSearchEngine(String value) async {
    if (!const {'baidu', 'bing', 'google'}.contains(value)) return;
    if (_searchEngine == value) return;
    _searchEngine = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_engineKey, value);
  }

  Future<void> setBrowserMode(String value) async {
    if (!const {'system', 'builtIn'}.contains(value)) return;
    if (_browserMode == value) return;
    _browserMode = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_browserKey, value);
  }

  Future<void> setSourceEnabled(String sourceId, bool enabled) async {
    if (!defaultSources.contains(sourceId)) return;
    final changed = enabled
        ? _enabledSources.add(sourceId)
        : _enabledSources.remove(sourceId);
    if (!changed) return;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_enabledSourcesKey, _enabledSources.toList());
  }
}
