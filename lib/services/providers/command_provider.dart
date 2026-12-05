import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lpinyin/lpinyin.dart';

import '../../models/search_item.dart';
import '../search_provider.dart';

/// 内置命令搜索提供者
/// 提供系统命令（锁定/关机/任务管理器等）和应用内命令（截图等）的搜索与执行
/// 支持中文、拼音首字母（jt）、拼音全拼（jietu）匹配
class CommandProvider implements SearchProvider {
  CommandProvider._();
  static final CommandProvider instance = CommandProvider._();

  @override
  String get id => 'command';

  @override
  bool ready = false;

  /// 应用内命令动作回调（由上层注册，如截图、清空剪贴板等）
  final Map<String, Future<void> Function()> _appCommandActions = {};

  /// 预构建的命令索引
  final List<_CommandEntry> _index = [];

  /// 系统命令定义
  static final List<_CommandDef> _systemCommands = [
    _CommandDef(
      name: '锁定电脑',
      keywords: ['锁定', 'lock', '锁屏', 'win+l'],
      icon: Icons.lock,
      action: 'system:lock',
    ),
    _CommandDef(
      name: '关机',
      keywords: ['关机', 'shutdown', 'poweroff', '关电脑'],
      icon: Icons.power_off,
      action: 'system:shutdown',
    ),
    _CommandDef(
      name: '重启',
      keywords: ['重启', 'restart', 'reboot', '重新启动'],
      icon: Icons.restart_alt,
      action: 'system:restart',
    ),
    _CommandDef(
      name: '睡眠',
      keywords: ['睡眠', 'sleep', '休眠', 'suspend'],
      icon: Icons.bedtime,
      action: 'system:sleep',
    ),
    _CommandDef(
      name: '任务管理器',
      keywords: ['任务管理器', 'taskmgr', 'task manager', '进程', '杀进程'],
      icon: Icons.assignment,
      action: 'system:taskmgr',
    ),
    _CommandDef(
      name: '运行对话框',
      keywords: ['运行', 'run', 'win+r', '运行对话框'],
      icon: Icons.play_circle,
      action: 'system:run',
    ),
    _CommandDef(
      name: '命令提示符',
      keywords: ['cmd', '命令提示符', '命令行', 'dos', '终端'],
      icon: Icons.terminal,
      action: 'system:cmd',
    ),
    _CommandDef(
      name: 'PowerShell',
      keywords: ['powershell', 'ps', 'powershell终端'],
      icon: Icons.code,
      action: 'system:powershell',
    ),
    _CommandDef(
      name: '清空回收站',
      keywords: ['清空回收站', '清空垃圾', 'clear recycle', '清理回收站'],
      icon: Icons.delete_sweep,
      action: 'system:empty-recycle',
    ),
    _CommandDef(
      name: '切换窗口',
      keywords: ['切换窗口', 'alt+tab', '窗口切换', '任务视图'],
      icon: Icons.tab,
      action: 'system:taskview',
    ),
    _CommandDef(
      name: '显示桌面',
      keywords: ['显示桌面', '桌面', 'win+d', '回到桌面'],
      icon: Icons.minimize,
      action: 'system:desktop',
    ),
  ];

  /// 应用内命令定义（动作由上层注册）
  static final List<_CommandDef> _appCommands = [
    _CommandDef(
      name: '截图',
      keywords: ['截图', 'screenshot', '截屏', 'capture', 'snip'],
      icon: Icons.camera_alt,
      action: 'app:screenshot',
    ),
    _CommandDef(
      name: '清空剪贴板',
      keywords: ['清空剪贴板', '清除剪贴板', 'clipboard clear', '清空粘贴板'],
      icon: Icons.cleaning_services,
      action: 'app:clear-clipboard',
    ),
    _CommandDef(
      name: '退出 ApexFast',
      keywords: ['退出', 'exit', 'quit', '关闭应用', '退出应用'],
      icon: Icons.logout,
      action: 'app:exit',
    ),
  ];

  /// 注册应用内命令动作
  void registerAppCommand(String action, Future<void> Function() handler) {
    _appCommandActions[action] = handler;
  }

  @override
  Future<void> init() async {
    if (ready) return;
    _buildIndex();
    ready = true;
  }

  /// 预构建索引（小写 + 拼音）
  void _buildIndex() {
    _index
      ..clear()
      ..addAll(
        [..._systemCommands, ..._appCommands].map((def) {
          // 拼音首字母，如 "截图" -> "jt"
          final pinyinInitials = PinyinHelper.getShortPinyin(def.name)
              .toLowerCase();
          // 拼音全拼（去空格），如 "截图" -> "jietu"
          final pinyinFull = PinyinHelper.getPinyin(
            def.name,
            format: PinyinFormat.WITHOUT_TONE,
          ).replaceAll(' ', '').toLowerCase();

          return _CommandEntry(
            name: def.name,
            nameLower: def.name.toLowerCase(),
            keywordsLower: def.keywords.map((k) => k.toLowerCase()).toList(),
            pinyinInitials: pinyinInitials,
            pinyinFull: pinyinFull,
            icon: def.icon,
            action: def.action,
          );
        }),
      );
  }

  @override
  List<SearchItem> search(String keyword) {
    final kw = keyword.trim().toLowerCase();
    if (kw.isEmpty) return [];

    final results = <SearchItem>[];
    for (final entry in _index) {
      // 匹配名称、关键词
      bool matched =
          entry.nameLower.contains(kw) ||
          entry.keywordsLower.any((k) => k.contains(kw));

      // 拼音首字母匹配
      if (!matched &&
          entry.pinyinInitials.isNotEmpty &&
          entry.pinyinInitials.contains(kw)) {
        matched = true;
      }

      // 拼音全拼匹配（短关键词<=2只做前缀匹配，避免跨字误匹配）
      if (!matched && entry.pinyinFull.isNotEmpty) {
        final fullMatch = kw.length <= 2
            ? entry.pinyinFull.startsWith(kw)
            : entry.pinyinFull.contains(kw);
        if (fullMatch) matched = true;
      }

      if (matched) {
        final isAppCommand = entry.action.startsWith('app:');
        results.add(
          SearchItem(
            id: 'command:${entry.action}',
            title: entry.name,
            subtitle: isAppCommand ? '应用内命令' : '系统命令',
            category: SearchCategory.command,
            icon: entry.icon,
            metadata: {'action': entry.action},
            searchTags: [
              entry.nameLower,
              ...entry.keywordsLower,
              if (entry.pinyinInitials.isNotEmpty) entry.pinyinInitials,
              if (entry.pinyinFull.isNotEmpty) entry.pinyinFull,
            ],
          ),
        );
      }
    }
    return results;
  }

  @override
  Future<void> activate(SearchItem item) async {
    final action = item.metadata?['action'] as String?;
    if (action == null) return;

    // 应用内命令：调用注册的回调
    if (action.startsWith('app:')) {
      final handler = _appCommandActions[action];
      if (handler != null) {
        await handler();
      }
      return;
    }

    // 系统命令：直接执行
    await _executeSystemCommand(action);
  }

  @override
  List<SearchItem> get indexedItems => _index
      .map(
        (entry) => SearchItem(
          id: 'command:${entry.action}',
          title: entry.name,
          subtitle: entry.action.startsWith('app:') ? '应用内命令' : '系统命令',
          category: SearchCategory.command,
          icon: entry.icon,
        ),
      )
      .toList(growable: false);

  Future<void> _executeSystemCommand(String action) async {
    try {
      switch (action) {
        case 'system:lock':
          await Process.start('rundll32.exe', ['user32.dll,LockWorkStation']);
          break;
        case 'system:shutdown':
          await Process.start('shutdown', ['/s', '/t', '0']);
          break;
        case 'system:restart':
          await Process.start('shutdown', ['/r', '/t', '0']);
          break;
        case 'system:sleep':
          await Process.start('rundll32.exe', [
            'powrprof.dll,SetSuspendState',
            '0',
            '1',
            '0',
          ]);
          break;
        case 'system:taskmgr':
          await Process.start('taskmgr.exe', []);
          break;
        case 'system:run':
          await Process.start('explorer.exe', [
            'shell:::{2559a1f3-21d7-11d4-bdaf-00c04f60b9f0}',
          ]);
          break;
        case 'system:cmd':
          await Process.start('cmd.exe', [
            '/k',
            'cd',
            '/d',
            Platform.environment['USERPROFILE'] ?? 'C:\\',
          ]);
          break;
        case 'system:powershell':
          await Process.start('powershell.exe', [
            '-NoExit',
            '-Command',
            'Set-Location',
            Platform.environment['USERPROFILE'] ?? 'C:\\',
          ]);
          break;
        case 'system:empty-recycle':
          await Process.start('cmd', [
            '/c',
            'echo',
            'Y|powershell',
            '-Command',
            'Clear-RecycleBin',
            '-Force',
          ]);
          break;
        case 'system:taskview':
          await Process.start('explorer.exe', [
            'shell:::{3080F90E-D7AD-11D9-BD98-0000947B0257}',
          ]);
          break;
        case 'system:desktop':
          await Process.start('cmd', [
            '/c',
            'powershell',
            '-Command',
            '(New-Object',
            '-ComObject',
            'Shell.Application).ToggleDesktop()',
          ]);
          break;
      }
    } catch (_) {
      // 执行失败静默处理
    }
  }
}

/// 命令定义
class _CommandDef {
  final String name;
  final List<String> keywords;
  final IconData icon;
  final String action;

  const _CommandDef({
    required this.name,
    required this.keywords,
    required this.icon,
    required this.action,
  });
}

/// 命令索引条目（预构建小写 + 拼音，避免搜索时重复转换）
class _CommandEntry {
  final String name;
  final String nameLower;
  final List<String> keywordsLower;
  final String pinyinInitials;
  final String pinyinFull;
  final IconData icon;
  final String action;

  const _CommandEntry({
    required this.name,
    required this.nameLower,
    required this.keywordsLower,
    required this.pinyinInitials,
    required this.pinyinFull,
    required this.icon,
    required this.action,
  });
}
