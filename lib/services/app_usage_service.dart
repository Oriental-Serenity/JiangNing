import 'dart:async';
import 'dart:convert';
import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:win32/win32.dart';

import '../models/app_usage_item.dart';
import '../models/app_usage_record.dart';
import 'json_repo.dart';
import 'background_timer_service.dart';

/// 使用记录统计范围
enum UsageRange { day, week, month }

extension UsageRangeX on UsageRange {
  /// 统计覆盖的天数
  int get spanDays {
    switch (this) {
      case UsageRange.day:
        return 1;
      case UsageRange.week:
        return 7;
      case UsageRange.month:
        return 30;
    }
  }
}

/// 应用使用记录服务：监听前台窗口、按天持久化到 JSON、支持日/周/月聚合
class AppUsageService extends ChangeNotifier {
  AppUsageService._();
  static final AppUsageService instance = AppUsageService._();

  static const String _legacyStorageKey = 'app_usage_data';

  /// 使用记录保留天数（更早的记录定期裁剪，避免 JSON 文件无限增长）。
  /// 日/周/月视图都在这个窗口内，裁剪不影响统计。
  static const int _retentionDays = 90;

  /// 今日内存累计（进程名 -> 条目），高频 tick 先写内存，再异步落库
  final Map<String, AppUsageItem> _todayUsage = {};

  String _currentProcess = '';
  int _lastTickMs = 0;
  bool _initialized = false;
  bool _tracking = false;
  Future<void> _flushQueue = Future.value();

  /// 当前选中的统计范围
  UsageRange _range = UsageRange.day;
  UsageRange get range => _range;

  /// 周/月视图聚合结果
  List<AppUsageItem> _rangeUsage = [];
  int _rangeTotalSeconds = 0;
  int _rangeActiveDays = 0;

  /// 今日每小时使用秒数（0-23），日视图柱状图用
  final Map<int, int> _hourlyUsage = {};

  /// 范围内每天总秒数（dateKey -> seconds），周/月视图柱状图用
  Map<String, int> _dailyTotals = {};

  /// 昨日总秒数（日视图"较昨日"对比用）
  int _yesterdayTotalSeconds = 0;

  Map<int, int> get hourlyUsage => Map.unmodifiable(_hourlyUsage);
  Map<String, int> get dailyTotals => Map.unmodifiable(_dailyTotals);
  int get yesterdayTotalSeconds => _yesterdayTotalSeconds;

  // ==================== 当前视图数据 ====================

  /// 当前视图（日/周/月）按时长降序的应用列表
  List<AppUsageItem> get currentRanked {
    if (_range == UsageRange.day) return _todayRanked;
    return _rangeUsage;
  }

  int get currentTotalSeconds =>
      _range == UsageRange.day ? _todayTotalSeconds : _rangeTotalSeconds;

  /// 范围内有记录的天数（日视图恒为 1）
  int get activeDaysInRange => _range == UsageRange.day ? 1 : _rangeActiveDays;

  /// 当前前台应用名
  String get currentAppName => _resolveAppName(_currentProcess);

  List<AppUsageItem> get _todayRanked {
    final list = _todayUsage.values.toList()
      ..sort((a, b) => b.durationSeconds.compareTo(a.durationSeconds));
    return list;
  }

  int get _todayTotalSeconds =>
      _todayUsage.values.fold(0, (sum, e) => sum + e.durationSeconds);

  // ==================== 初始化 ====================

  Future<void> init() async {
    if (_initialized) return;
    await _migrateLegacy();
    await _pruneOldRecords();
    await _loadTodayUsage();
    _initialized = true;
    startTracking();
    await _loadYesterdayTotal();
    await setRange(UsageRange.day);
  }

  /// 删除超过保留期的历史使用记录（按 dateKey 字典序裁剪）。
  Future<void> _pruneOldRecords() async {
    final cutoff = _dateKey(
      DateTime.now().subtract(const Duration(days: _retentionDays - 1)),
    );
    final before = JsonRepo.instance.usage.length;
    JsonRepo.instance.usage.removeWhere((r) => r.dateKey.compareTo(cutoff) < 0);
    if (JsonRepo.instance.usage.length != before) {
      await JsonRepo.instance.persistUsage();
    }
  }

  void startTracking() {
    if (_tracking) return;
    _tracking = true;
    _lastTickMs = DateTime.now().millisecondsSinceEpoch;
    BackgroundTimerService.instance.addTickListener(_onTick);
  }

  void stopTracking() {
    if (!_tracking) return;
    _tracking = false;
    BackgroundTimerService.instance.removeTickListener(_onTick);
  }

  // ==================== 范围切换 ====================

  Future<void> setRange(UsageRange r) async {
    _range = r;
    await _reloadRange();
    notifyListeners();
  }

  Future<void> _reloadRange() async {
    if (_range == UsageRange.day) {
      _rangeUsage = [];
      _rangeTotalSeconds = 0;
      _rangeActiveDays = 1;
      return;
    }
    final now = DateTime.now();
    final end = _dateKey(now);
    final start = _dateKey(now.subtract(Duration(days: _range.spanDays - 1)));
    try {
      final records = JsonRepo.instance.usage
          .where((r) => r.dateKey.compareTo(start) >= 0 && r.dateKey.compareTo(end) <= 0)
          .toList();

      final Map<String, AppUsageItem> agg = {};
      final Set<String> days = {};
      for (final r in records) {
        days.add(r.dateKey);
        final item = agg.putIfAbsent(
          r.processName,
          () => AppUsageItem(
            processName: r.processName,
            appName: r.appName.isEmpty
                ? _resolveAppName(r.processName)
                : r.appName,
            exePath: r.exePath,
          ),
        );
        item.durationSeconds += r.durationSeconds;
        if (r.exePath.isNotEmpty) item.exePath = r.exePath;
      }
      _rangeUsage = agg.values.toList()
        ..sort((a, b) => b.durationSeconds.compareTo(a.durationSeconds));
      _rangeTotalSeconds = records.fold<int>(
        0,
        (s, r) => s + r.durationSeconds,
      );
      _rangeActiveDays = days.length;

      // 按天聚合总时长，供周/月柱状图使用
      final Map<String, int> daily = {};
      for (final r in records) {
        final secs = r.durationSeconds;
        daily[r.dateKey] = (daily[r.dateKey] ?? 0) + secs;
      }
      _dailyTotals = daily;
    } catch (_) {
      // 仓库未就绪时静默，下次 tick 重试
    }
  }

  // ==================== 核心计时 ====================

  void _onTick() {
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final todayKey = _dateKey(now);
    final storedKey = _dateKey(
      DateTime.fromMillisecondsSinceEpoch(_lastTickMs),
    );

    // 跨天：把昨日内存数据按昨日 key 落库，再清空开始新的一天
    if (todayKey != storedKey && _todayUsage.isNotEmpty) {
      _flushToStore(dateKey: storedKey);
      unawaited(_pruneOldRecords());
      _todayUsage.clear();
      _hourlyUsage.clear();
      _yesterdayTotalSeconds = _range == UsageRange.day
          ? totalSecondsForDate(storedKey)
          : _yesterdayTotalSeconds;
    }

    final exePath = _getForegroundProcessPath();
    if (exePath.isNotEmpty) {
      final elapsed = ((nowMs - _lastTickMs) / 1000).round().clamp(1, 5);
      final parts = exePath.split(r'\');
      final processName = parts.last.toLowerCase();

      final item = _todayUsage.putIfAbsent(
        processName,
        () => AppUsageItem(
          processName: processName,
          appName: _resolveAppName(processName),
          exePath: exePath,
        ),
      );
      if (item.exePath.isEmpty) item.exePath = exePath;
      item.durationSeconds += elapsed;
      item.lastActiveAt = nowMs;
      _currentProcess = processName;
      _hourlyUsage[now.hour] = (_hourlyUsage[now.hour] ?? 0) + elapsed;

      // 约每 10 秒落库一次
      if (item.durationSeconds % 10 < elapsed) {
        _flushToStore();
      }
    }

    _lastTickMs = nowMs;
    notifyListeners();

    // 周/月视图下同步刷新范围聚合
    if (_range != UsageRange.day) {
      _reloadRange();
    }
  }

  // ==================== 落库 ====================

  Future<void> _loadTodayUsage() async {
    _todayUsage.clear();
    try {
      final todayKey = _dateKey(DateTime.now());
      final records = JsonRepo.instance.usage
          .where((r) => r.dateKey == todayKey)
          .toList();
      for (final record in records) {
        final item = _todayUsage.putIfAbsent(
          record.processName,
          () => AppUsageItem(
            processName: record.processName,
            appName: record.appName.isEmpty
                ? _resolveAppName(record.processName)
                : record.appName,
            exePath: record.exePath,
            lastActiveAt: record.lastActiveAt?.millisecondsSinceEpoch,
          ),
        );
        item.durationSeconds += record.durationSeconds;
        if (record.exePath.isNotEmpty) item.exePath = record.exePath;
        final activeAt = record.lastActiveAt?.millisecondsSinceEpoch;
        if (activeAt != null && activeAt > item.lastActiveAt) {
          item.lastActiveAt = activeAt;
        }
      }
    } catch (error) {
      debugPrint('恢复今日使用记录失败: $error');
    }
  }

  Future<void> _flushToStore({String? dateKey}) {
    if (_todayUsage.isEmpty) return Future.value();
    final snapshot = _todayUsage.values
        .map(
          (item) => AppUsageItem(
            processName: item.processName,
            appName: item.appName,
            exePath: item.exePath,
            durationSeconds: item.durationSeconds,
            lastActiveAt: item.lastActiveAt,
          ),
        )
        .toList(growable: false);
    final key = dateKey ?? _dateKey(DateTime.now());
    final task = _flushQueue.then((_) => _persistSnapshot(snapshot, key));
    _flushQueue = task.catchError((_) {});
    return task;
  }

  Future<void> _persistSnapshot(
    List<AppUsageItem> snapshot,
    String dateKey,
  ) async {
    try {
      final repo = JsonRepo.instance;
      for (final item in snapshot) {
        AppUsageRecord? existing;
        for (final r in repo.usage) {
          if (r.dateKey == dateKey && r.processName == item.processName) {
            existing = r;
            break;
          }
        }
        if (existing != null) {
          existing.durationSeconds = item.durationSeconds;
          existing.appName = item.appName;
          existing.exePath = item.exePath;
          existing.lastActiveAt =
              DateTime.fromMillisecondsSinceEpoch(item.lastActiveAt);
        } else {
          final record = AppUsageRecord(
            dateKey: dateKey,
            processName: item.processName,
            appName: item.appName,
            exePath: item.exePath,
            durationSeconds: item.durationSeconds,
            lastActiveAt: DateTime.fromMillisecondsSinceEpoch(item.lastActiveAt),
          );
          repo.assignUsageId(record);
          repo.usage.add(record);
        }
      }
      await repo.persistUsage();
    } catch (_) {
      // 忽略写入失败，保留内存数据待下次重试
    }
  }

  // ==================== 旧 SharedPreferences 迁移 ====================

  Future<void> _migrateLegacy() async {
    try {
      final repo = JsonRepo.instance;
      final prefs = await SharedPreferences.getInstance();
      final todayKey = _dateKey(DateTime.now());
      final existingToday = repo.usage.where((r) => r.dateKey == todayKey);
      if (existingToday.isNotEmpty) return;

      final raw = prefs.getString('$_legacyStorageKey$todayKey');
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw) as List<dynamic>;
      for (final e in list) {
        final m = e as Map<String, dynamic>;
        final lastMs = m['lastActiveAt'] as int?;
        final record = AppUsageRecord(
          dateKey: todayKey,
          processName: m['processName'] as String,
          appName: m['appName'] as String? ?? '',
          exePath: m['exePath'] as String? ?? '',
          durationSeconds: m['durationSeconds'] as int? ?? 0,
          lastActiveAt: lastMs == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(lastMs),
        );
        repo.assignUsageId(record);
        repo.usage.add(record);
      }
      await repo.persistUsage();
    } catch (_) {
      // 迁移失败不影响使用
    }
  }

  // ==================== Win32 获取前台进程路径 ====================

  String _getForegroundProcessPath() {
    try {
      final hwnd = GetForegroundWindow();
      if (hwnd == 0) return '';

      final pidPtr = calloc<Uint32>();
      GetWindowThreadProcessId(hwnd, pidPtr);
      final pid = pidPtr.value;
      calloc.free(pidPtr);
      if (pid == 0) return '';

      const processQueryLimited = 0x1000;
      final processHandle = OpenProcess(processQueryLimited, FALSE, pid);
      if (processHandle == 0) return '';

      final buffer = calloc<Uint16>(512).cast<Utf16>();
      final sizePtr = calloc<Uint32>();
      sizePtr.value = 512;

      String path = '';
      final result = QueryFullProcessImageName(
        processHandle,
        0,
        buffer,
        sizePtr,
      );
      if (result != 0) {
        path = buffer.toDartString();
      }

      calloc.free(buffer);
      calloc.free(sizePtr);
      CloseHandle(processHandle);

      return path;
    } catch (_) {
      return '';
    }
  }

  // ==================== 进程名 -> 友好名称 ====================

  static final Map<String, String> _appNameMap = {
    'chrome.exe': 'Google Chrome',
    'msedge.exe': 'Microsoft Edge',
    'firefox.exe': 'Firefox',
    'code.exe': 'Visual Studio Code',
    'devenv.exe': 'Visual Studio',
    'idea64.exe': 'IntelliJ IDEA',
    'pycharm64.exe': 'PyCharm',
    'webstorm64.exe': 'WebStorm',
    'goland64.exe': 'GoLand',
    'clion64.exe': 'CLion',
    'rider64.exe': 'JetBrains Rider',
    'android-studio.exe': 'Android Studio',
    'studio64.exe': 'Android Studio',
    'wechat.exe': '微信',
    'wechatapp.exe': '微信',
    'qq.exe': 'QQ',
    'tim.exe': 'TIM',
    'dingtalk.exe': '钉钉',
    'dingtalklauncher.exe': '钉钉',
    'feishu.exe': '飞书',
    'lark.exe': '飞书',
    'wps.exe': 'WPS Office',
    'wpscloudsvr.exe': 'WPS Office',
    'et.exe': 'WPS表格',
    'wpp.exe': 'WPS演示',
    'winword.exe': 'Microsoft Word',
    'excel.exe': 'Microsoft Excel',
    'powerpnt.exe': 'Microsoft PowerPoint',
    'outlook.exe': 'Microsoft Outlook',
    'onenote.exe': 'OneNote',
    'notepad++.exe': 'Notepad++',
    'notepad.exe': '记事本',
    'explorer.exe': '文件资源管理器',
    'taskmgr.exe': '任务管理器',
    'cmd.exe': '命令提示符',
    'powershell.exe': 'PowerShell',
    'windowsterminal.exe': 'Windows Terminal',
    'wt.exe': 'Windows Terminal',
    'git-bash.exe': 'Git Bash',
    'bash.exe': 'WSL Bash',
    'spotify.exe': 'Spotify',
    'cloudmusic.exe': '网易云音乐',
    'qqmusic.exe': 'QQ音乐',
    'kugou.exe': '酷狗音乐',
    'vlc.exe': 'VLC 播放器',
    'potplayer.exe': 'PotPlayer',
    'photoshop.exe': 'Adobe Photoshop',
    'illustrator.exe': 'Adobe Illustrator',
    'premiere.exe': 'Adobe Premiere',
    'afterfx.exe': 'Adobe After Effects',
    'figma.exe': 'Figma',
    'sketchup.exe': 'SketchUp',
    'blender.exe': 'Blender',
    'unity.exe': 'Unity Hub',
    'unrealeditor.exe': 'Unreal Engine',
    'steam.exe': 'Steam',
    'epicgameslauncher.exe': 'Epic Games',
    'wegame.exe': 'WeGame',
    'lol.exe': '英雄联盟',
    'leagueclient.exe': '英雄联盟',
    'genshinimpact.exe': '原神',
    'yuanshen.exe': '原神',
    'minecraft.exe': 'Minecraft',
    'javaw.exe': 'Java 应用',
    'java.exe': 'Java 应用',
    'python.exe': 'Python',
    'pythonw.exe': 'Python',
    'node.exe': 'Node.js',
    'npm.exe': 'npm',
    'pnpm.exe': 'pnpm',
    'yarn.exe': 'Yarn',
    'docker.exe': 'Docker',
    'docker desktop.exe': 'Docker Desktop',
    'vmware.exe': 'VMware',
    'virtualbox.exe': 'VirtualBox',
    'postman.exe': 'Postman',
    'insomnia.exe': 'Insomnia',
    'jetbrains-toolbox.exe': 'JetBrains Toolbox',
    'everything.exe': 'Everything',
    '7zfm.exe': '7-Zip',
    'winrar.exe': 'WinRAR',
    'snippingtool.exe': '截图工具',
    'greenshot.exe': 'Greenshot',
    'snipaste.exe': 'Snipaste',
    'obs64.exe': 'OBS Studio',
    'obs32.exe': 'OBS Studio',
    'xmind.exe': 'XMind',
    'typora.exe': 'Typora',
    'obsidian.exe': 'Obsidian',
    'notion.exe': 'Notion',
    'joplin.exe': 'Joplin',
    'logseq.exe': 'Logseq',
    'apexfast.exe': 'ApexFast',
  };

  String _resolveAppName(String processName) {
    if (processName.isEmpty) return '';
    final name = _appNameMap[processName];
    if (name != null) return name;
    var base = processName;
    if (base.endsWith('.exe')) {
      base = base.substring(0, base.length - 4);
    }
    if (base.isEmpty) return processName;
    return base[0].toUpperCase() + base.substring(1);
  }

  // ==================== 工具 ====================

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  /// 查询指定日期的总秒数
  int totalSecondsForDate(String dateKey) {
    try {
      return JsonRepo.instance.usage
          .where((r) => r.dateKey == dateKey)
          .fold<int>(0, (s, r) => s + r.durationSeconds);
    } catch (_) {
      return 0;
    }
  }

  Future<void> _loadYesterdayTotal() async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    _yesterdayTotalSeconds = totalSecondsForDate(_dateKey(yesterday));
  }

  /// 手动触发保存（退出应用时调用）
  Future<void> flush() async {
    await _flushToStore();
  }

  /// 清除今日记录
  Future<void> clearToday() async {
    _todayUsage.clear();
    await _flushQueue;
    final todayKey = _dateKey(DateTime.now());
    try {
      JsonRepo.instance.usage.removeWhere((r) => r.dateKey == todayKey);
      await JsonRepo.instance.persistUsage();
    } catch (_) {}
    await _reloadRange();
    notifyListeners();
  }

  /// 清除全部使用记录（内存 + 本地 JSON）
  Future<void> clearAll() async {
    _todayUsage.clear();
    _hourlyUsage.clear();
    _dailyTotals = {};
    _rangeUsage = [];
    _rangeTotalSeconds = 0;
    _rangeActiveDays = 0;
    _yesterdayTotalSeconds = 0;
    await _flushQueue;
    try {
      JsonRepo.instance.usage.clear();
      await JsonRepo.instance.persistUsage();
    } catch (_) {}
    await _reloadRange();
    notifyListeners();
  }

  /// 数据被外部修改（导入/清除）后刷新内存与当前视图
  Future<void> reload() async {
    await _flushQueue;
    _hourlyUsage.clear();
    _dailyTotals = {};
    _rangeUsage = [];
    _rangeTotalSeconds = 0;
    _rangeActiveDays = 0;
    await _loadTodayUsage();
    await _loadYesterdayTotal();
    await _reloadRange();
    notifyListeners();
  }

  @override
  void dispose() {
    stopTracking();
    flush();
    super.dispose();
  }
}
