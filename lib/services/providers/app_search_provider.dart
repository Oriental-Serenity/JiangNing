import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:lpinyin/lpinyin.dart';

import '../../models/search_item.dart';
import '../search_provider.dart';
import '../search_matcher.dart';

/// 已安装应用搜索提供者
/// 扫描 Windows 开始菜单 + 桌面的 .lnk / .exe，提供应用搜索
class AppSearchProvider implements SearchProvider {
  AppSearchProvider._();
  static final AppSearchProvider instance = AppSearchProvider._();

  @override
  String get id => 'app';

  @override
  bool ready = false;

  /// 预构建的小写名称索引（避免搜索时重复 toLowerCase）
  final List<_AppIndexEntry> _index = [];

  /// 快捷别名映射：输入缩写即可快速定位对应应用
  static const Map<String, String> _aliases = {
    // JetBrains 系列
    'as': 'Android Studio',
    'android': 'Android Studio',
    'idea': 'IntelliJ IDEA',
    'pycharm': 'PyCharm',
    'clion': 'CLion',
    'goland': 'GoLand',
    'webstorm': 'WebStorm',
    'rider': 'Rider',
    // Adobe 系列
    'ps': 'Photoshop',
    'photoshop': 'Photoshop',
    'pr': 'Premiere Pro',
    'premiere': 'Premiere Pro',
    'ae': 'After Effects',
    'ai': 'Illustrator',
    'lr': 'Lightroom',
    'id': 'InDesign',
    // 常用工具
    'code': 'Visual Studio Code',
    'vscode': 'Visual Studio Code',
    'chrome': 'Google Chrome',
    'edge': 'Microsoft Edge',
    'figma': 'Figma',
    'github': 'GitHub',
    'obs': 'OBS',
    'xmind': 'Xmind',
    'typora': 'Typora',
    'postman': 'Postman',
    'docker': 'Docker',
    'vmware': 'VMware',
    // 国内常用
    'wx': '微信',
    'wechat': '微信',
    'qq': 'QQ',
    'dingtalk': '钉钉',
    'dd': '钉钉',
    'feishu': '飞书',
    'lark': '飞书',
    'wecom': '企业微信',
    'qywx': '企业微信',
    'wps': 'WPS',
    'office': 'Microsoft Office',
    'word': 'Microsoft Word',
    'excel': 'Microsoft Excel',
    'ppt': 'PowerPoint',
    '网易云': '网易云音乐',
    'wyy': '网易云音乐',
    'bilibili': '哔哩哔哩',
    'b站': '哔哩哔哩',
    'bzhan': '哔哩哔哩',
    '腾讯会议': '腾讯会议',
    'meeting': '腾讯会议',
    '百度网盘': '百度网盘',
    'wangpan': '百度网盘',
    'aliyun': '阿里云盘',
    '剪映': '剪映',
    'jianying': '剪映',
    'steam': 'Steam',
    'epic': 'Epic',
    'lol': '英雄联盟',
    'notion': 'Notion',
    'evernote': '印象笔记',
    'yxbj': '印象笔记',
    '语雀': '语雀',
    'yuque': '语雀',
    'navicat': 'Navicat',
    'xshell': 'Xshell',
    'securecrt': 'SecureCRT',
    'virtualbox': 'VirtualBox',
    'git': 'Git',
    'svn': 'TortoiseSVN',
    'nvidia': 'NVIDIA',
    'amd': 'AMD',
    'intel': 'Intel',
  };

  /// 多巴胺配色盘（按名称哈希分配）
  static const List<dynamic> _palette = [
    0xFF5B8DEF,
    0xFFFF6B6B,
    0xFF4CAF50,
    0xFFFF8C42,
    0xFF9B59B6,
    0xFF4ECDC4,
    0xFFFF6B9D,
    0xFF2C3E50,
  ];

  @override
  Future<void> init() async {
    if (ready) return;
    await _scanInstalledApps();
    ready = true;
  }

  /// 扫描 Windows 开始菜单 + 桌面，构建索引
  Future<void> _scanInstalledApps() async {
    final programData =
        Platform.environment['PROGRAMDATA'] ?? r'C:\ProgramData';
    final appData =
        Platform.environment['APPDATA'] ??
        '${Platform.environment['USERPROFILE']}\\AppData\\Roaming';
    final userProfile = Platform.environment['USERPROFILE'] ?? '';
    final public = Platform.environment['PUBLIC'] ?? r'C:\Users\Public';

    final startMenuDirs = [
      Directory('$programData\\Microsoft\\Windows\\Start Menu'),
      Directory('$appData\\Microsoft\\Windows\\Start Menu'),
    ];
    final desktopPaths = <String>{
      '$userProfile\\Desktop',
      '$public\\Desktop',
      if (Platform.environment['OneDrive'] case final oneDrive?)
        '$oneDrive\\Desktop',
    };
    final desktopDirs = desktopPaths.map(Directory.new).toList();

    final seen = <String>{};
    final entries = <_AppIndexEntry>[];

    // 开始菜单（递归 .lnk）
    for (final dir in startMenuDirs) {
      if (!await dir.exists()) continue;
      try {
        await for (final entity in dir.list(
          recursive: true,
          followLinks: false,
        )) {
          if (entity is File && entity.path.toLowerCase().endsWith('.lnk')) {
            final name = p.basenameWithoutExtension(entity.path);
            if (seen.add(name) && !_isNoise(name)) {
              entries.add(_buildEntry(name, entity.path));
            }
          }
        }
      } catch (_) {
        // 忽略无权限目录
      }
    }

    // 桌面（.lnk + .exe，非递归）
    for (final dir in desktopDirs) {
      if (!await dir.exists()) continue;
      try {
        await for (final entity in dir.list(
          recursive: false,
          followLinks: false,
        )) {
          if (entity is! File) continue;
          final lower = entity.path.toLowerCase();
          if (lower.endsWith('.lnk') || lower.endsWith('.exe')) {
            final name = p.basenameWithoutExtension(entity.path);
            if (seen.add(name) && !_isNoise(name)) {
              entries.add(_buildEntry(name, entity.path));
            }
          }
        }
      } catch (_) {
        // 忽略无权限目录
      }
    }

    await _appendStartApps(entries, seen);

    entries.sort((a, b) => a.name.compareTo(b.name));
    _index
      ..clear()
      ..addAll(entries);
  }

  /// 补充未落地为快捷方式的 Windows 注册应用，包括 UWP 和控制面板等系统入口。
  Future<void> _appendStartApps(
    List<_AppIndexEntry> entries,
    Set<String> seen,
  ) async {
    if (!Platform.isWindows) return;
    try {
      const script = r'''[Console]::OutputEncoding=[Text.Encoding]::UTF8;
Get-StartApps | Select-Object Name,AppID | ConvertTo-Json -Compress''';
      final result = await Process.run(
        'powershell.exe',
        ['-NoProfile', '-NonInteractive', '-Command', script],
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );
      if (result.exitCode != 0) return;
      final output = (result.stdout as String).trim();
      if (output.isEmpty) return;
      final decoded = jsonDecode(output);
      final apps = decoded is List ? decoded : [decoded];
      for (final raw in apps) {
        if (raw is! Map) continue;
        final name = raw['Name']?.toString().trim() ?? '';
        final appId = raw['AppID']?.toString().trim() ?? '';
        if (name.isEmpty || appId.isEmpty || !seen.add(name)) continue;
        final isExecutablePath = p.isAbsolute(appId);
        entries.add(
          _buildEntry(
            name,
            isExecutablePath ? appId : 'shell:AppsFolder\\$appId',
            iconPath: _systemAppIconPath(appId),
          ),
        );
      }
    } catch (_) {
      // UWP 枚举失败不影响 Win32 快捷方式搜索。
    }
  }

  /// 过滤卸载、帮助、文档等非应用快捷方式
  bool _isNoise(String name) {
    const keywords = [
      '卸载',
      'uninstall',
      '帮助',
      'help',
      '文档',
      'documentation',
      '网址',
      'website',
      '手册',
      'manual',
      '快捷方式',
      'license',
      'readme',
      'changelog',
    ];
    final lower = name.toLowerCase();
    return keywords.any((k) => lower.contains(k));
  }

  /// 构建索引条目（计算拼音首字母和全拼）
  _AppIndexEntry _buildEntry(String name, String lnkPath, {String? iconPath}) {
    // 拼音首字母，如 "微信" -> "wx"
    final initials = PinyinHelper.getShortPinyin(name).toLowerCase();
    // 拼音全拼（去空格），如 "微信" -> "weixin"
    final full = PinyinHelper.getPinyin(
      name,
      format: PinyinFormat.WITHOUT_TONE,
    ).replaceAll(' ', '').toLowerCase();
    final acronym = SearchMatcher.acronym(name);

    return _AppIndexEntry(
      name: name,
      nameLower: name.toLowerCase(),
      lnkPath: lnkPath,
      iconPath: iconPath,
      pinyinInitials: initials,
      pinyinFull: full,
      acronym: acronym,
    );
  }

  /// 少数系统应用只暴露 AppsFolder 标识，无法直接作为图标源交给 Shell。
  /// 控制面板对应的可执行文件是 Windows 固定入口，作为该场景的兼容回退。
  String? _systemAppIconPath(String appId) {
    if (appId != 'Microsoft.Windows.ControlPanel') return null;
    final windowsDirectory = Platform.environment['WINDIR'] ?? r'C:\Windows';
    return '$windowsDirectory\\System32\\control.exe';
  }

  @override
  List<SearchItem> search(String keyword) {
    final kw = keyword.trim().toLowerCase();
    if (kw.isEmpty) return [];

    final results = <SearchItem>[];
    final seen = <String>{};

    // 1. 别名精确匹配，优先展示（高 matchScore 确保排最前）
    if (_aliases.containsKey(kw)) {
      final target = _aliases[kw]!.toLowerCase();
      for (final entry in _index) {
        if (entry.nameLower.contains(target) && seen.add(entry.name)) {
          results.add(_toSearchItem(entry, matchScore: 100));
        }
      }
    }

    // 2. 名称模糊匹配
    for (final entry in _index) {
      if (entry.nameLower.contains(kw) && seen.add(entry.name)) {
        results.add(_toSearchItem(entry));
      }
    }

    // 3. 拼音首字母匹配（如 wx -> 微信）
    for (final entry in _index) {
      if (entry.pinyinInitials.isNotEmpty &&
          entry.pinyinInitials.contains(kw) &&
          seen.add(entry.name)) {
        results.add(_toSearchItem(entry));
      }
    }

    // 4. 英文单词缩写匹配（如 vsc -> Visual Studio Code）
    for (final entry in _index) {
      if (entry.acronym.isNotEmpty &&
          entry.acronym.startsWith(kw) &&
          seen.add(entry.name)) {
        results.add(_toSearchItem(entry));
      }
    }

    // 5. 拼音全拼匹配（如 weixin -> 微信）
    // 短关键词(<=2)只做前缀匹配，避免跨字误匹配（如 as -> 同花顺 tonghuashun）
    for (final entry in _index) {
      if (entry.pinyinFull.isEmpty) continue;
      final match = kw.length <= 2
          ? entry.pinyinFull.startsWith(kw)
          : entry.pinyinFull.contains(kw);
      if (match && seen.add(entry.name)) {
        results.add(_toSearchItem(entry));
      }
    }

    return results;
  }

  SearchItem _toSearchItem(_AppIndexEntry entry, {int matchScore = 0}) {
    final bgColor = Color(
      _palette[entry.name.hashCode.abs() % _palette.length],
    );
    return SearchItem(
      id: 'app:${entry.name}',
      title: entry.name,
      subtitle: entry.lnkPath,
      category: SearchCategory.app,
      iconBg: bgColor,
      lnkPath: entry.lnkPath,
      iconPath: entry.iconPath,
      matchScore: matchScore,
      searchTags: [
        entry.nameLower,
        if (entry.pinyinInitials.isNotEmpty) entry.pinyinInitials,
        if (entry.pinyinFull.isNotEmpty) entry.pinyinFull,
        if (entry.acronym.isNotEmpty) entry.acronym,
      ],
    );
  }

  @override
  Future<void> activate(SearchItem item) async {
    final lnk = item.lnkPath;
    if (lnk == null || lnk.isEmpty) return;
    try {
      if (lnk.startsWith(r'shell:AppsFolder\')) {
        await Process.start('explorer.exe', [lnk]);
      } else {
        await Process.start('cmd', ['/c', 'start', '', lnk], runInShell: true);
      }
    } catch (_) {
      // 启动失败静默处理
    }
  }

  /// 按名称查找应用（供最近使用记录恢复时使用）
  SearchItem? findByName(String name) {
    for (final entry in _index) {
      if (entry.name == name) return _toSearchItem(entry);
    }
    return null;
  }

  /// 全部应用（供外部遍历）
  List<SearchItem> get allApps =>
      _index.map(_toSearchItem).toList(growable: false);

  @override
  List<SearchItem> get indexedItems => allApps;
}

/// 应用索引条目（预构建小写名称 + 拼音，避免搜索时重复转换）
class _AppIndexEntry {
  final String name;
  final String nameLower;
  final String lnkPath;
  final String? iconPath;
  final String pinyinInitials; // 拼音首字母，如 "wx"
  final String pinyinFull; // 拼音全拼（去空格），如 "weixin"
  final String acronym; // 英文单词缩写，如 "vsc"

  const _AppIndexEntry({
    required this.name,
    required this.nameLower,
    required this.lnkPath,
    required this.iconPath,
    required this.pinyinInitials,
    required this.pinyinFull,
    required this.acronym,
  });
}
