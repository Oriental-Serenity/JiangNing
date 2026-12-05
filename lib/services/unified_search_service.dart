import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/search_item.dart';
import 'search_provider.dart';
import 'providers/app_search_provider.dart';
import 'providers/system_settings_provider.dart';
import 'providers/file_explorer_provider.dart';
import 'providers/command_provider.dart';
import 'providers/web_search_provider.dart';
import 'providers/create_task_provider.dart';
import 'providers/note_search_provider.dart';
import 'search_history_service.dart';
import 'search_matcher.dart';
import 'search_settings_service.dart';
import 'app_settings_service.dart';

/// 统一搜索服务
/// 聚合所有搜索提供者，提供防抖、缓存、增量过滤、相关性评分
class UnifiedSearchService {
  UnifiedSearchService._();
  static final UnifiedSearchService instance = UnifiedSearchService._();

  /// 防抖延迟（毫秒）
  static const int _debounceMs = 150;

  /// 缓存最大条目数
  static const int _maxCache = 20;

  /// 所有搜索提供者（常规搜索）
  late final List<SearchProvider> _providers;

  /// 网页搜索兜底提供者（无结果时使用）
  final WebSearchProvider _webProvider = WebSearchProvider.instance;

  /// 创建待办兜底提供者（无结果时使用）
  final CreateTaskProvider _taskProvider = CreateTaskProvider.instance;

  /// 笔记搜索提供者
  final NoteSearchProvider _noteProvider = NoteSearchProvider.instance;

  /// 搜索结果变更回调
  ValueChanged<List<SearchItem>>? onResultsChanged;

  /// 防抖定时器
  Timer? _debounceTimer;

  /// 搜索结果缓存（keyword -> 评分后的结果）
  final Map<String, List<SearchItem>> _cache = {};

  /// 最近一次查询关键词（用于增量过滤）
  String _lastKeyword = '';

  /// 最近一次查询结果（用于增量过滤）
  List<SearchItem> _lastResults = [];

  /// 是否已初始化
  bool _initialized = false;

  /// 初始化所有提供者
  Future<void> init() async {
    if (_initialized) return;

    _providers = [
      AppSearchProvider.instance,
      SystemSettingsProvider.instance,
      FileExplorerProvider.instance,
      CommandProvider.instance,
      NoteSearchProvider.instance,
    ];

    // 并行初始化所有提供者 + 搜索历史 + 兜底提供者
    await Future.wait([
      ..._providers.map((p) => p.init()),
      _webProvider.init(),
      _taskProvider.init(),
      _noteProvider.init(),
      SearchHistoryService.instance.init(),
    ]);
    SearchSettingsService.instance.addListener(_handleSearchSettingsChanged);
    AppSettingsService.instance.addListener(_handleAppSettingsChanged);
    _initialized = true;
  }

  void _handleAppSettingsChanged() {
    _cache.clear();
    final keyword = _lastKeyword;
    if (keyword.isNotEmpty) {
      _lastKeyword = '';
      _lastResults = [];
      _executeSearch(keyword);
    }
  }

  void _handleSearchSettingsChanged() {
    final keyword = _lastKeyword;
    _cache.clear();
    _lastKeyword = '';
    _lastResults = [];
    if (keyword.isNotEmpty) {
      _executeSearch(keyword);
    }
  }

  /// 提交搜索查询（带防抖）
  void query(String keyword) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: _debounceMs), () {
      _executeSearch(keyword.trim());
    });
  }

  /// 立即执行搜索（跳过防抖，用于 Enter 等即时场景）
  void queryNow(String keyword) {
    _debounceTimer?.cancel();
    _executeSearch(keyword.trim());
  }

  /// 清空搜索（返回空结果）
  void clear() {
    _debounceTimer?.cancel();
    _lastKeyword = '';
    _lastResults = [];
    onResultsChanged?.call([]);
  }

  /// 执行搜索核心逻辑
  void _executeSearch(String rawKeyword) {
    final keyword = rawKeyword.toLowerCase();
    if (keyword.isEmpty) {
      _lastKeyword = '';
      _lastResults = [];
      onResultsChanged?.call([]);
      return;
    }

    // 1. 命中缓存
    final cached = _cache[keyword];
    if (cached != null) {
      _lastKeyword = keyword;
      _lastResults = cached;
      onResultsChanged?.call(cached);
      return;
    }

    List<SearchItem> results;

    // 2. 增量过滤：新关键词是上次关键词的前缀时，在上次结果中过滤
    // 短关键词（<=3字符）强制全量搜索，确保别名（as/ps/wx等）能命中
    if (keyword.length > 3 &&
        _lastKeyword.isNotEmpty &&
        keyword.startsWith(_lastKeyword) &&
        _lastResults.isNotEmpty) {
      results = _filterFromLastResults(keyword);
    } else {
      // 3. 全量搜索：遍历所有提供者
      results = _searchAllProviders(keyword);
    }

    // 4. 无匹配结果时，追加网页搜索 + 创建待办 兜底
    if (results.isEmpty) {
      results = [
        if (SearchSettingsService.instance.isEnabled(_webProvider.id))
          ..._webProvider.search(keyword),
        if (SearchSettingsService.instance.isEnabled(_taskProvider.id))
          ..._taskProvider.search(keyword),
      ];
    }

    // 5. 相关性评分排序
    results = _rankResults(results, keyword);

    // 6. 写入缓存
    _cache[keyword] = results;
    if (_cache.length > _maxCache) {
      _cache.remove(_cache.keys.first);
    }

    _lastKeyword = keyword;
    _lastResults = results;
    onResultsChanged?.call(results);
  }

  /// 增量过滤：在上次结果集中按新关键词过滤
  List<SearchItem> _filterFromLastResults(String keyword) {
    return _lastResults.where((item) {
      return SearchMatcher.matches(item.title, item.searchTags, keyword) ||
          item.subtitle.toLowerCase().contains(keyword);
    }).toList();
  }

  /// 全量搜索所有提供者
  List<SearchItem> _searchAllProviders(String keyword) {
    final results = <SearchItem>[];
    final seen = <String>{};
    for (final provider in _providers) {
      if (!provider.ready ||
          !SearchSettingsService.instance.isEnabled(provider.id)) {
        continue;
      }
      for (final item in provider.search(keyword)) {
        if (seen.add(item.id)) {
          results.add(item);
        }
      }
    }
    return _removeSystemEntryDuplicates(results);
  }

  /// AppsFolder 中的控制面板是系统实际注册的应用入口，优先于目录里的兼容项。
  /// 避免同一次搜索展示两个完全相同的“控制面板”。
  List<SearchItem> _removeSystemEntryDuplicates(List<SearchItem> items) {
    final hasControlPanelApp = items.any(
      (item) =>
          item.category == SearchCategory.app &&
          item.lnkPath == r'shell:AppsFolder\Microsoft.Windows.ControlPanel',
    );
    if (!hasControlPanelApp) return items;

    return items
        .where(
          (item) =>
              item.id != 'setting:control.exe' ||
              item.category != SearchCategory.setting,
        )
        .toList(growable: false);
  }

  /// 相关性评分排序
  List<SearchItem> _rankResults(List<SearchItem> items, String keyword) {
    final kw = keyword.toLowerCase();
    final scored = items.map((item) {
      double score = SearchMatcher.scoreTitle(item.title, kw);

      // 高优先级匹配（如用户别名）高于普通精确匹配。
      if (item.matchScore > 0) {
        score += item.matchScore * 12;
      }

      // 副标题匹配加分
      if (item.subtitle.toLowerCase().contains(kw)) {
        score += 10;
      }

      // 搜索标签匹配（如拼音首字母、拼音全拼）
      score += SearchMatcher.scoreTags(item.searchTags, kw);

      // 笔记类基础加权：拼音/标签匹配时笔记自动大幅靠前，优先于英文子串巧合匹配
      if (item.category == SearchCategory.note) {
        score += 100;
      }

      // 与 ZTools 一致，在相近匹配质量下略微优先系统应用。
      if (item.category == SearchCategory.app) score += 30;

      // 无匹配时的兜底入口：网页搜索优先于创建待办。
      if (item.category == SearchCategory.web) score += 20;

      // 最近使用加权（所有类型：应用、笔记等，最近用过的自动靠前）
      score += _recentBoost(item);

      return _ScoredItem(item: item, score: score);
    }).toList();

    scored.sort((a, b) {
      if (b.score != a.score) return b.score.compareTo(a.score);
      return a.item.title.compareTo(b.item.title);
    });

    return scored.map((s) => s.item).toList();
  }

  /// 最近使用加权（由 AppLauncherService 提供，此处通过回调获取）
  double Function(SearchItem) _recentBoost = (_) => 0;

  /// 设置最近使用加权函数
  void setRecentBoost(double Function(SearchItem) booster) {
    _recentBoost = booster;
    _cache.clear();
  }

  /// 返回指定搜索来源当前已索引的条目。
  List<SearchItem>? indexedItemsFor(String sourceId) {
    if (!_initialized ||
        sourceId == _webProvider.id ||
        sourceId == _taskProvider.id) {
      return null;
    }
    for (final provider in _providers) {
      if (provider.id == sourceId) return provider.indexedItems;
    }
    return const [];
  }

  /// 激活选中项（委托给对应提供者），并记录搜索历史
  Future<void> activate(SearchItem item, {String? keyword}) async {
    // 记录搜索历史
    if (keyword != null && keyword.trim().isNotEmpty) {
      await SearchHistoryService.instance.add(keyword);
    }

    // 网页搜索兜底
    if (item.category == SearchCategory.web) {
      await _webProvider.activate(item);
      return;
    }

    // 创建待办兜底
    if (item.category == SearchCategory.task) {
      await _taskProvider.activate(item);
      return;
    }

    for (final provider in _providers) {
      if (item.id.startsWith('${provider.id}:')) {
        await provider.activate(item);
        _cache.clear();
        return;
      }
    }
  }

  /// 注册应用内命令动作（透传给 CommandProvider）
  void registerAppCommand(String action, Future<void> Function() handler) {
    CommandProvider.instance.registerAppCommand(action, handler);
  }

  /// 释放资源
  void dispose() {
    _debounceTimer?.cancel();
    SearchSettingsService.instance.removeListener(_handleSearchSettingsChanged);
    AppSettingsService.instance.removeListener(_handleAppSettingsChanged);
    _cache.clear();
  }
}

/// 带评分的搜索项（内部排序用）
class _ScoredItem {
  final SearchItem item;
  final double score;

  const _ScoredItem({required this.item, required this.score});
}
