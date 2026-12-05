import 'package:shared_preferences/shared_preferences.dart';

/// 搜索历史记录服务（单例）
/// 持久化用户搜索过的关键词，空输入时展示历史记录
class SearchHistoryService {
  SearchHistoryService._();
  static final SearchHistoryService instance = SearchHistoryService._();

  static const String _historyKey = 'search_history';
  static const int _maxHistory = 15;

  List<String> _history = [];
  SharedPreferences? _prefs;
  bool _initialized = false;

  /// 初始化：加载持久化的搜索历史
  Future<void> init() async {
    if (_initialized) return;
    _prefs = await SharedPreferences.getInstance();
    _history = _prefs?.getStringList(_historyKey) ?? [];
    _initialized = true;
  }

  /// 添加一条搜索历史（去重、置顶、限长）
  Future<void> add(String keyword) async {
    final kw = keyword.trim();
    if (kw.isEmpty) return;

    _history.removeWhere((h) => h.toLowerCase() == kw.toLowerCase());
    _history.insert(0, kw);
    if (_history.length > _maxHistory) {
      _history = _history.sublist(0, _maxHistory);
    }
    await _save();
  }

  /// 删除一条历史记录
  Future<void> remove(String keyword) async {
    _history.removeWhere((h) => h == keyword);
    await _save();
  }

  /// 清空全部历史
  Future<void> clear() async {
    _history.clear();
    await _save();
  }

  /// 获取搜索历史（不可修改）
  List<String> get history => List.unmodifiable(_history);

  /// 是否有历史记录
  bool get hasHistory => _history.isNotEmpty;

  Future<void> _save() async {
    await _prefs?.setStringList(_historyKey, _history);
  }
}
