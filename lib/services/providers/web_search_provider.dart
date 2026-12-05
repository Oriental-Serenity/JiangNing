import 'dart:io';
import 'package:flutter/material.dart';

import '../../models/search_item.dart';
import '../search_provider.dart';
import '../search_settings_service.dart';
import '../../navigator_key.dart';
import '../../pages/embedded_browser_page.dart';

/// 网页搜索兜底提供者
/// 当其他提供者无匹配时，提供"网页搜索"入口，点击后用默认浏览器打开百度搜索
class WebSearchProvider implements SearchProvider {
  WebSearchProvider._();
  static final WebSearchProvider instance = WebSearchProvider._();

  @override
  String get id => 'web';

  @override
  bool ready = false;

  @override
  List<SearchItem> get indexedItems => const [];

  /// 默认搜索引擎（百度）
  static const _searchUrls = {
    'baidu': 'https://www.baidu.com/s?wd=',
    'bing': 'https://www.bing.com/search?q=',
    'google': 'https://www.google.com/search?q=',
  };

  @override
  Future<void> init() async {
    ready = true;
  }

  @override
  List<SearchItem> search(String keyword) {
    final kw = keyword.trim();
    if (kw.isEmpty) return [];

    return [
      SearchItem(
        id: 'web:$kw',
        title: '网页搜索 "$kw"',
        subtitle: '在浏览器中搜索',
        category: SearchCategory.web,
        icon: Icons.public,
        iconBg: const Color(0xFF4ECDC4),
        target:
            '${_searchUrls[SearchSettingsService.instance.searchEngine] ?? _searchUrls['baidu']}${Uri.encodeQueryComponent(kw)}',
      ),
    ];
  }

  @override
  Future<void> activate(SearchItem item) async {
    final url = item.target;
    if (url == null || url.isEmpty) return;
    try {
      if (SearchSettingsService.instance.browserMode == 'builtIn') {
        final context = appNavigatorKey.currentContext;
        if (context != null) {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => EmbeddedBrowserPage(initialUrl: url),
            ),
          );
        }
        return;
      }
      await Process.start('cmd', ['/c', 'start', '', url], runInShell: true);
    } catch (_) {
      // 打开失败静默处理
    }
  }
}
