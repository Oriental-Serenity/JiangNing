import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 自定义文件夹条目
class CustomFolder {
  final String name;
  final String path;
  final int searchDepth;

  const CustomFolder({
    required this.name,
    required this.path,
    this.searchDepth = 1,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'path': path,
    'searchDepth': searchDepth,
  };

  factory CustomFolder.fromJson(Map<String, dynamic> json) => CustomFolder(
    name: json['name'] as String,
    path: json['path'] as String,
    searchDepth: (json['searchDepth'] as num?)?.toInt() ?? 1,
  );
}

/// 自定义文件夹持久化服务。
/// 用户可在搜索设置里添加/删除自己常用的文件夹，会参与全局搜索。
class CustomFolderService extends ChangeNotifier {
  CustomFolderService._();
  static final CustomFolderService instance = CustomFolderService._();

  static const String _key = 'custom_folders';
  static const String _depthKey = 'folder_search_depths';

  final List<CustomFolder> _folders = [];
  final Map<String, int> _depths = {};

  /// 所有自定义文件夹（不可修改视图）
  List<CustomFolder> get folders => List.unmodifiable(_folders);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key);
    final rawDepths = prefs.getString(_depthKey);
    _depths.clear();
    if (rawDepths != null) {
      try {
        final decoded = jsonDecode(rawDepths) as Map<String, dynamic>;
        decoded.forEach((path, value) {
          _depths[path] = (value as num).toInt().clamp(0, 5);
        });
      } catch (_) {}
    }
    _folders.clear();
    if (raw == null) {
      notifyListeners();
      return;
    }
    // 过滤掉本机不存在的路径（云端同步过来的其他设备路径自动跳过）。
    for (final s in raw) {
      try {
        final f = CustomFolder.fromJson(jsonDecode(s) as Map<String, dynamic>);
        if (f.path.isEmpty) continue;
        if (await Directory(f.path).exists()) {
          _folders.add(f);
        }
      } catch (_) {}
    }
    notifyListeners();
  }

  /// 添加自定义文件夹，同名同路径自动去重。
  Future<void> add(String name, String path) async {
    final trimmedName = name.trim();
    final trimmedPath = path.trim();
    if (trimmedName.isEmpty || trimmedPath.isEmpty) return;
    // 去重：路径相同则跳过
    if (_folders.any((f) => f.path == trimmedPath)) return;
    _folders.add(CustomFolder(name: trimmedName, path: trimmedPath));
    await _persist();
    notifyListeners();
  }

  /// 按路径删除自定义文件夹。
  Future<void> remove(String path) async {
    final before = _folders.length;
    _folders.removeWhere((f) => f.path == path);
    if (_folders.length == before) return;
    await _persist();
    notifyListeners();
  }

  Future<void> setSearchDepth(String path, int depth) async {
    final index = _folders.indexWhere((folder) => folder.path == path);
    final normalized = depth.clamp(0, 5);
    if (index < 0) {
      if (_depths[path] == normalized) return;
      _depths[path] = normalized;
      await _persistDepths();
      notifyListeners();
      return;
    }
    final current = _folders[index];
    if (current.searchDepth == normalized) return;
    _folders[index] = CustomFolder(
      name: current.name,
      path: current.path,
      searchDepth: normalized,
    );
    await _persist();
    notifyListeners();
  }

  int searchDepthFor(String path) =>
      _depths[path] ??
      (_folders
          .firstWhere(
            (folder) => folder.path == path,
            orElse: () => const CustomFolder(name: '', path: ''),
          )
          .searchDepth);

  bool isCustomPath(String path) {
    if (path.isEmpty) return false;
    return _folders.any((f) => f.path == path);
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _key,
      _folders.map((f) => jsonEncode(f.toJson())).toList(),
    );
  }

  Future<void> _persistDepths() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_depthKey, jsonEncode(_depths));
  }
}
