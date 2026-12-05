import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/clipboard_entry.dart';
import 'clipboard_service.dart';
import 'app_settings_service.dart';

/// 剪贴板历史服务：监听剪贴板变化，自动记录并分类，持久化存储
class ClipboardHistoryService {
  static const String _storageKey = 'apexfast_clipboard_history';
  static const Duration _pollInterval = Duration(milliseconds: 800);

  ClipboardHistoryService._internal();
  static final ClipboardHistoryService instance = ClipboardHistoryService._internal();

  /// 最大记录条数（由 AppSettingsService 配置，默认 200）
  int get _maxEntries => AppSettingsService.instance.clipboardMaxCount;

  final List<ClipboardEntry> _entries = [];
  Timer? _timer;
  bool _initialized = false;
  String _lastText = '';
  int _lastImageHash = 0;

  List<ClipboardEntry> get entries => List.unmodifiable(_entries);

  /// 按类型分组
  Map<ClipboardType, List<ClipboardEntry>> get grouped {
    final map = <ClipboardType, List<ClipboardEntry>>{};
    for (final e in _entries) {
      map.putIfAbsent(e.type, () => []).add(e);
    }
    return map;
  }

  Future<void> init() async {
    if (_initialized) return;
    await _load();
    applyMaxCount();
    _initialized = true;
    startWatching();
  }

  /// 按当前设置的最大条数裁剪尾部条目，并持久化
  void applyMaxCount() {
    final max = _maxEntries;
    var changed = false;
    while (_entries.length > max) {
      _entries.removeLast();
      changed = true;
    }
    if (changed) _persist();
  }

  void startWatching() {
    _timer?.cancel();
    _timer = Timer.periodic(_pollInterval, (_) => _checkClipboard());
  }

  void stopWatching() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _checkClipboard() async {
    try {
      // 1. 检查文本
      final data = await Clipboard.getData('text/plain');
      final text = data?.text ?? '';
      if (text.isNotEmpty && text != _lastText) {
        _lastText = text;
        _addTextEntry(text);
      }

      // 2. 检查图片
      if (ClipboardService.instance.hasImage()) {
        final image = await ClipboardService.instance.getImage();
        if (image != null) {
          final hash = image.width * 10000 + image.height;
          if (hash != _lastImageHash) {
            _lastImageHash = hash;
            await _addImageEntry(image);
          }
          image.dispose();
        }
      }
    } catch (_) {
      // 剪贴板被其他程序占用时静默跳过，等下一次轮询
    }
  }

  void _addTextEntry(String text) {
    // 去重：相同内容移到最前
    final existingIdx = _entries.indexWhere(
      (e) => e.type != ClipboardType.image && e.content == text,
    );
    if (existingIdx != -1) {
      final existing = _entries.removeAt(existingIdx);
      _entries.insert(0, existing);
      _persist();
      return;
    }

    final type = _classifyText(text);
    final entry = ClipboardEntry.create(type: type, content: text);
    _entries.insert(0, entry);
    if (_entries.length > _maxEntries) {
      _entries.removeLast();
    }
    _persist();
  }

  Future<void> _addImageEntry(ui.Image image) async {
    // 保存图片到本地临时目录
    final dir = Directory.systemTemp;
    final path = '${dir.path}\\apexfast_clip_${DateTime.now().millisecondsSinceEpoch}.png';
    final saved = await ClipboardService.instance.saveImage(image, path);
    if (saved == null) return;

    final entry = ClipboardEntry.create(
      type: ClipboardType.image,
      content: saved,
      preview: '${image.width}x${image.height}',
    );
    _entries.insert(0, entry);
    if (_entries.length > _maxEntries) {
      _entries.removeLast();
    }
    _persist();
  }

  ClipboardType _classifyText(String text) {
    final trimmed = text.trim();
    // 链接
    if (RegExp(r'^https?://\S+', caseSensitive: false).hasMatch(trimmed)) {
      return ClipboardType.link;
    }
    // 文件路径（Windows）
    if (RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(trimmed) ||
        RegExp(r'^\\\\\S+').hasMatch(trimmed)) {
      return ClipboardType.file;
    }
    return ClipboardType.text;
  }

  /// 将条目移到最前面（点击使用后调用）
  void moveToFront(String id) {
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx <= 0) return; // 已在最前或不存在
    final entry = _entries.removeAt(idx);
    _entries.insert(0, entry);
    _persist();
  }

  /// 复制条目内容回剪贴板，并将条目移到最前面
  Future<void> copyToClipboard(ClipboardEntry entry) async {
    if (entry.type == ClipboardType.image) {
      final file = File(entry.content);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        codec.dispose();
        await ClipboardService.instance.copyImage(frame.image);
        frame.image.dispose();
      }
    } else {
      await Clipboard.setData(ClipboardData(text: entry.content));
      _lastText = entry.content;
    }
    // 使用后移到最前面
    moveToFront(entry.id);
  }

  /// 删除条目
  Future<void> delete(String id) async {
    _entries.removeWhere((e) => e.id == id);
    await _persist();
  }

  /// 清空历史
  Future<void> clear() async {
    _entries.clear();
    await _persist();
  }

  /// 从存储重新加载剪贴板历史（导入/清除后刷新）
  Future<void> reload() async {
    await _load();
    // 合并/恢复可能写入超过上限的条目，装载后立即按当前设置裁剪并落盘
    applyMaxCount();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        _entries.clear();
        for (final e in list) {
          _entries.add(ClipboardEntry.fromJson(e as Map<String, dynamic>));
        }
      } catch (_) {
        _entries.clear();
      }
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final data = _entries.map((e) => e.toJson()).toList();
    await prefs.setString(_storageKey, jsonEncode(data));
  }
}
