import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_service.dart';
import 'backup_entity_codec.dart';
import 'custom_folder_service.dart';
import 'json_repo.dart';
import 'note_service.dart';
import 'task_service.dart';
import 'task_widget_service.dart';

/// 本地优先的待办/笔记增量云同步。
/// 页面只读写本地 JSON 仓库；本服务只推送本地改动、拉取远端增量，按实体 updatedAt 最后写入胜出。
class CloudSyncService extends ChangeNotifier {
  CloudSyncService._();
  static final CloudSyncService instance = CloudSyncService._();

  String _userKey(String base) => '$base:${AuthService.instance.userId ?? 'anonymous'}';

  Timer? _timer;
  StreamSubscription<AuthState>? _authSub;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  VoidCallback? _taskChangesListener;
  VoidCallback? _noteChangesListener;
  VoidCallback? _folderChangesListener;
  RealtimeChannel? _channel;
  Timer? _changeDebounce;
  bool _running = false;
  bool _syncing = false;
  bool _syncQueued = false;
  DateTime? _lastSyncAt;
  String? _lastError;
  String _lastSyncSummary = '无更改';
  final Set<String> _remoteAppliedKeys = <String>{};

  bool get isSyncing => _syncing;
  DateTime? get lastSyncAt => _lastSyncAt;
  String? get lastError => _lastError;
  String get lastSyncSummary => _lastSyncSummary;

  SupabaseClient get _client => Supabase.instance.client;

  Future<void> start() async {
    if (_running) return;
    _running = true;
    _authSub = AuthService.instance.authState.listen((state) {
      if (state.event == AuthChangeEvent.signedIn ||
          state.event == AuthChangeEvent.tokenRefreshed) {
        _subscribeRealtime();
        if (state.event == AuthChangeEvent.signedIn) {
          unawaited(syncAfterLogin());
        } else {
          unawaited(syncNow());
        }
      } else if (state.event == AuthChangeEvent.signedOut) {
        _unsubscribeRealtime();
      }
    });
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((r) => r != ConnectivityResult.none)) {
        unawaited(syncNow());
      }
    });
    _taskChangesListener = () => _scheduleLocalSync();
    _noteChangesListener = () => _scheduleLocalSync();
    _folderChangesListener = () => _scheduleLocalSync();
    TaskService.instance.addListener(_taskChangesListener!);
    NoteService.instance.addListener(_noteChangesListener!);
    CustomFolderService.instance.addListener(_folderChangesListener!);
    _timer = Timer.periodic(const Duration(minutes: 5), (_) => syncNow());
    if (AuthService.instance.isLoggedIn) {
      _subscribeRealtime();
      await syncAfterLogin();
    }
  }

  Future<void> stop() async {
    _running = false;
    _timer?.cancel();
    await _authSub?.cancel();
    await _connectivitySub?.cancel();
    if (_taskChangesListener != null) {
      TaskService.instance.removeListener(_taskChangesListener!);
    }
    if (_noteChangesListener != null) {
      NoteService.instance.removeListener(_noteChangesListener!);
    }
    if (_folderChangesListener != null) {
      CustomFolderService.instance.removeListener(_folderChangesListener!);
    }
    _taskChangesListener = null;
    _noteChangesListener = null;
    _folderChangesListener = null;
    _changeDebounce?.cancel();
    _unsubscribeRealtime();
  }

  void _scheduleLocalSync() {
    if (!_running || !AuthService.instance.isLoggedIn) return;
    _changeDebounce?.cancel();
    _changeDebounce = Timer(const Duration(milliseconds: 800), syncNow);
  }

  /// 一轮同步：先拉远端增量合并，再推本地改动。
  Future<void> syncNow() async {
    if (!_running || !AuthService.instance.isLoggedIn) return;
    if (_syncing) {
      _syncQueued = true;
      return;
    }
    _syncing = true;
    _lastError = null;
    notifyListeners();
    try {
      // 水线记为本轮开始前的时刻：同步进行中产生的删除/改动，时间戳一定晚于此，
      // 下一轮一定会被推到，避免卡在竞态窗口里丢更新。
      final syncStart = DateTime.now().toUtc();
      _remoteAppliedKeys.clear();
      final pulled = await _pullRemoteChanges();
      final pushed = await _pushLocalChanges();
      _lastSyncSummary = pulled == 0 && pushed == 0
          ? '无更改'
          : '同步完成：拉取 $pulled 项，上传 $pushed 项';
      // 拉到的远端数据本就已在服务端，本轮结束后本地改动点不再回推。
      await _markPushed(syncStart);
      _remoteAppliedKeys.clear();
      _lastSyncAt = DateTime.now();
      unawaited(TaskWidgetService.refresh());
    } catch (error) {
      _lastError = error.toString();
      debugPrint('Cloud sync failed: $error');
    } finally {
      _syncing = false;
      notifyListeners();
      if (_syncQueued) {
        _syncQueued = false;
        unawaited(syncNow());
      }
    }
  }

  /// 登录后显式同步。
  Future<void> syncAfterLogin() async {
    if (!AuthService.instance.isLoggedIn) return;
    await syncNow();
  }

  // ==================== 拉取增量 ====================

  Future<int> _pullRemoteChanges() async {
    final prefs = await SharedPreferences.getInstance();
    final cursor = prefs.getString(_userKey('sync_cursor')) ?? '1970-01-01T00:00:00Z';
    final cursorTie = prefs.getString(_userKey('sync_cursor_tie')) ?? '';

    final rows = await _client
        .from('entity_records')
        .select('entity_type,sync_id,payload,updated_at')
        .gte('updated_at', cursor)
        .order('updated_at', ascending: true)
        .order('entity_type', ascending: true)
        .order('sync_id', ascending: true);

    final list = (rows as List).cast<Map<String, dynamic>>().where((row) {
      final updatedAt = row['updated_at'] as String;
      final tie = '${row['entity_type']}:${row['sync_id']}';
      return updatedAt != cursor || tie.compareTo(cursorTie) > 0;
    }).toList();
    if (list.isEmpty) return 0;
    for (final row in list) {
      _remoteAppliedKeys.add('${row['entity_type']}:${row['sync_id']}');
    }

    // 先处理分组，再处理实体，保证任务/笔记能解析 groupSyncId。
    for (final row in list) {
      final type = row['entity_type'] as String;
      final payload = Map<String, dynamic>.from(row['payload'] as Map);
      switch (type) {
        case 'taskGroup':
          if (payload['deleted'] == true) {
            await TaskService.instance.removeRemoteTaskGroup(row['sync_id'] as String);
          } else {
            await TaskService.instance.upsertRemoteGroup(payload);
          }
          break;
        case 'noteGroup':
          if (payload['deleted'] == true) {
            await NoteService.instance.removeRemoteNoteGroup(row['sync_id'] as String);
          } else {
            await NoteService.instance.upsertRemoteGroup(payload);
          }
          break;
        case 'appSettings':
          await _applySettingsPayload(payload);
          break;
      }
    }
    for (final row in list) {
      final type = row['entity_type'] as String;
      final payload = Map<String, dynamic>.from(row['payload'] as Map);
      switch (type) {
        case 'task':
          final gid = TaskService.instance
              .localGroupIdFor(payload['groupSyncId'] as String?);
          await TaskService.instance.upsertRemoteTask(payload, gid);
          break;
        case 'note':
          final gid = NoteService.instance
              .localGroupIdFor(payload['groupSyncId'] as String?);
          await NoteService.instance.upsertRemoteNote(payload, gid);
          break;
      }
    }

    // 推进水线到本批最后一条的服务器时间。
    final newCursor = list.last['updated_at'] as String;
    final newCursorTie = '${list.last['entity_type']}:${list.last['sync_id']}';
    await prefs.setString(_userKey('sync_cursor'), newCursor);
    await prefs.setString(_userKey('sync_cursor_tie'), newCursorTie);

    // 通知 UI 刷新（异步，不阻塞）。
    unawaited(TaskService.instance.refresh());
    NoteService.instance.refresh();
    return list.length;
  }

  // ==================== 推送本地改动 ====================

  Future<int> _pushLocalChanges() async {
    final prefs = await SharedPreferences.getInstance();
    final lastPushRaw = prefs.getString(_userKey('sync_last_push'));
    final lastPush = lastPushRaw == null
        ? DateTime.fromMillisecondsSinceEpoch(0)
        : DateTime.tryParse(lastPushRaw) ??
              DateTime.fromMillisecondsSinceEpoch(0);

    final repo = JsonRepo.instance;
    final changes = <Map<String, dynamic>>[];

    for (final g in repo.taskGroups) {
      if (_remoteAppliedKeys.contains('taskGroup:${g.syncId}')) continue;
      if (!g.updatedAt.isAfter(lastPush)) continue;
      changes.add({
        'entity_type': 'taskGroup',
        'sync_id': g.syncId,
        'payload': BackupEntityCodec.taskGroupToJson(g),
      });
    }
    for (final g in repo.noteGroups) {
      if (_remoteAppliedKeys.contains('noteGroup:${g.syncId}')) continue;
      if (!g.updatedAt.isAfter(lastPush)) continue;
      changes.add({
        'entity_type': 'noteGroup',
        'sync_id': g.syncId,
        'payload': BackupEntityCodec.noteGroupToJson(g),
      });
    }
    for (final t in repo.tasks) {
      if (_remoteAppliedKeys.contains('task:${t.syncId}')) continue;
      if (!t.updatedAt.isAfter(lastPush)) continue;
      final payload = BackupEntityCodec.taskToJson(t);
      payload['groupSyncId'] = TaskService.instance.groupSyncIdOf(t.groupId);
      changes.add({
        'entity_type': 'task',
        'sync_id': t.syncId,
        'payload': payload,
      });
    }
    for (final n in repo.notes) {
      if (_remoteAppliedKeys.contains('note:${n.syncId}')) continue;
      if (!n.updatedAt.isAfter(lastPush)) continue;
      final payload = BackupEntityCodec.noteToJson(n);
      payload['groupSyncId'] = NoteService.instance.groupSyncIdOf(n.groupId);
      changes.add({
        'entity_type': 'note',
        'sync_id': n.syncId,
        'payload': payload,
      });
    }
    // 永久删除/删分组：实体已不在本地仓库，用 tombstone 推一条 deleted=true。
    for (final tb in repo.tombstones) {
      if (_remoteAppliedKeys.contains('${tb.entityType}:${tb.syncId}')) continue;
      if (!tb.deletedAt.isAfter(lastPush)) continue;
      changes.add({
        'entity_type': tb.entityType,
        'sync_id': tb.syncId,
        'payload': {
          'syncId': tb.syncId,
          'deleted': true,
          'updatedAt': tb.deletedAt.toIso8601String(),
        },
      });
    }

    // 文件夹索引设置：全局唯一一条，每次 push 都带（数据量小，幂等覆盖）。
    final settingsPayload = await _collectSettingsPayload();
    changes.add({
      'entity_type': 'appSettings',
      'sync_id': 'global',
      'payload': settingsPayload,
    });

    if (changes.isEmpty) return 0;
    debugPrint('Cloud sync push: ${changes.length} changed entities');
    await _client.rpc('push_entities', params: {'changes': changes});
    return changes.length;
  }

  /// 记录本地已推送时点：之后只推送此后被编辑的实体。
  Future<void> _markPushed(DateTime at) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey('sync_last_push'), at.toIso8601String());
  }

  void _subscribeRealtime() {
    if (_channel != null || !AuthService.instance.isLoggedIn) return;
    _channel = _client.channel('entity_records_${AuthService.instance.userId}')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'entity_records',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: AuthService.instance.userId!,
        ),
        callback: (_) => unawaited(syncNow()),
      )
      ..subscribe();
  }

  void _unsubscribeRealtime() {
    final channel = _channel;
    _channel = null;
    if (channel != null) unawaited(_client.removeChannel(channel));
  }

  /// 收集要云同步的本地设置（仅文件夹索引，设备相关但跨 Windows 有意义）。
  Future<Map<String, dynamic>> _collectSettingsPayload() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'custom_folders': prefs.getStringList('custom_folders') ?? [],
      'folder_search_depths': prefs.getString('folder_search_depths'),
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
  }

  /// 应用云端设置到本地。路径不存在的文件夹由 CustomFolderService 初始化时过滤，
  /// 这里只负责写回 SharedPreferences 并触发服务重建索引。
  Future<void> _applySettingsPayload(Map<String, dynamic> payload) async {
    final prefs = await SharedPreferences.getInstance();
    if (payload.containsKey('custom_folders')) {
      final folders = (payload['custom_folders'] as List?)
          ?.map((e) => e as String)
          .toList() ?? const [];
      await prefs.setStringList('custom_folders', folders);
    }
    if (payload.containsKey('folder_search_depths')) {
      final depths = payload['folder_search_depths'];
      if (depths is String) {
        await prefs.setString('folder_search_depths', depths);
      }
    }
    // 临时摘监听，避免 init() 的 notifyListeners 反向触发 _scheduleLocalSync 死循环。
    if (_folderChangesListener != null) {
      CustomFolderService.instance.removeListener(_folderChangesListener!);
    }
    await CustomFolderService.instance.init();
    if (_folderChangesListener != null) {
      CustomFolderService.instance.addListener(_folderChangesListener!);
    }
  }

  @override
  void dispose() {
    unawaited(stop());
    super.dispose();
  }
}
