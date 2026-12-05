import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lpinyin/lpinyin.dart';

import '../../models/search_item.dart';
import '../app_settings_service.dart';
import '../custom_folder_service.dart';
import '../search_provider.dart';

/// 文件资源管理器搜索提供者
/// 索引桌面/下载/文档/图片及用户自定义文件夹下的文件名，支持按文件名/拼音搜索并打开。
/// 索引在后台异步构建，限制深度与文件数量以控制内存。
class FileExplorerProvider implements SearchProvider {
  FileExplorerProvider._();
  static final FileExplorerProvider instance = FileExplorerProvider._();

  @override
  String get id => 'folder';

  @override
  bool ready = false;

  /// 每个根目录最多索引的文件数
  static const int _maxFilesPerRoot = 800;

  /// 跳过的目录名（系统/缓存/依赖目录）
  static const Set<String> _skippedDirs = {
    'node_modules',
    '.git',
    '.svn',
    '.idea',
    '.vscode',
    '\$RECYCLE.BIN',
    'System Volume Information',
    'AppData',
    'Application Data',
    'Local Settings',
    'Cookies',
  };

  /// 索引条目（文件夹 + 文件统一用此结构）
  final List<_IndexedEntry> _index = [];
  int _buildGeneration = 0;

  @override
  Future<void> init() async {
    if (ready) return;
    CustomFolderService.instance.addListener(_rebuild);
    AppSettingsService.instance.addListener(_rebuild);
    // 立即标记就绪，索引在后台慢慢构建，不阻塞启动
    ready = true;
    _buildIndex();
  }

  Future<void> _rebuild() async {
    await _buildIndex();
  }

  /// 等待文件夹索引完成，供设置弹窗在修改层级后立即刷新。
  Future<void> rebuildNow() => _buildIndex();

  /// 构建索引：自定义文件夹 + 内置文件夹，每个目录递归扫描文件名
  Future<void> _buildIndex() async {
    final generation = ++_buildGeneration;
    final userProfile =
        Platform.environment['USERPROFILE'] ?? r'C:\Users\Default';

    // 从注册表读取用户文件夹的真实位置（用户可能把下载/文档迁到了其他盘）
    final known = await _readKnownFolders();

    final rootDirs = <_RootDir>[
      // 自定义文件夹排最前
      for (final custom in CustomFolderService.instance.folders)
        _RootDir(
          path: custom.path,
          label: custom.name,
          maxDepth: custom.searchDepth,
        ),
      // 内置用户文件夹（优先用注册表读到的真实路径，回退到默认位置）
      _RootDir(path: known['Desktop'] ?? '$userProfile\\Desktop', label: '桌面'),
      _RootDir(
        path: known['Downloads'] ?? '$userProfile\\Downloads',
        label: '下载',
      ),
    ];

    final result = <_IndexedEntry>[];
    final seenPaths = <String>{};

    for (final root in rootDirs) {
      final rootDir = Directory(root.path);
      if (!await rootDir.exists()) continue;

      // 文件夹入口本身
      result.add(
        _IndexedEntry(
          name: root.label,
          path: root.path,
          isFile: false,
          isRoot: true,
          keywords: [root.label, root.path],
          icon: Icons.folder,
          subtitle: root.path,
        ),
      );
      seenPaths.add(root.path.toLowerCase());

      // 递归扫描文件
      await _scanFiles(
        root.path,
        root.path,
        0,
        root.maxDepth ?? CustomFolderService.instance.searchDepthFor(root.path),
        result,
        seenPaths,
      );
    }

    if (generation != _buildGeneration) return;
    _index
      ..clear()
      ..addAll(result);
  }

  /// 从注册表读取用户已知文件夹的真实路径。
  /// Windows 允许用户把下载/文档/桌面等迁到其他盘，注册表 `User Shell Folders`
  /// 记录了实际位置（值可能含 %USERPROFILE% 等环境变量，需展开）。
  Future<Map<String, String>> _readKnownFolders() async {
    const key =
        r'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders';
    try {
      final result = await Process.run('reg', ['query', key]);
      if (result.exitCode != 0) return {};
      final out = result.stdout.toString();
      final map = <String, String>{};

      // 注册表值名 → 我们的标签
      const mapping = {
        'Desktop': 'Desktop',
        'Personal': 'Documents',
        'My Pictures': 'Pictures',
        '{374DE290-123F-4565-9164-39C4925E467B}': 'Downloads',
      };

      for (final line in out.split('\n')) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || trimmed.startsWith('HKEY_')) continue;
        // 格式:  值名    REG_EXPAND_SZ    路径
        final parts = trimmed.split(RegExp(r'\s{2,}'));
        if (parts.length < 3) continue;
        final valueName = parts[0].trim();
        final rawPath = parts[2].trim();
        final label = mapping[valueName];
        if (label == null) continue;
        map[label] = _expandEnv(rawPath);
      }
      return map;
    } catch (_) {
      return {};
    }
  }

  /// 展开字符串中的 %VAR% 环境变量
  static String _expandEnv(String input) {
    var result = input;
    Platform.environment.forEach((key, value) {
      result = result.replaceAll('%$key%', value);
    });
    return result;
  }

  /// 递归扫描目录下的文件
  Future<void> _scanFiles(
    String rootPath,
    String dirPath,
    int depth,
    int maxDepth,
    List<_IndexedEntry> out,
    Set<String> seenPaths,
  ) async {
    if (depth > maxDepth) return;
    if (out.length >= _maxFilesPerRoot * 6) return; // 全局硬上限

    final dir = Directory(dirPath);
    late Stream<FileSystemEntity> entities;
    try {
      entities = dir.list(followLinks: false);
    } catch (_) {
      return;
    }

    await for (final entity in entities) {
      if (out.length >= _maxFilesPerRoot * 6) return;

      final name = entity.path.split(Platform.pathSeparator).last;

      // 跳过隐藏文件/目录
      if (name.startsWith('.') || name.startsWith('~')) continue;

      if (entity is Directory) {
        // 跳过系统/缓存目录
        if (_skippedDirs.contains(name)) continue;
        final lowerPath = entity.path.toLowerCase();
        if (seenPaths.add(lowerPath)) {
          out.add(
            _IndexedEntry(
              name: name,
              path: entity.path,
              isFile: false,
              keywords: [name, entity.path],
              icon: Icons.folder,
              subtitle: dirPath,
            ),
          );
        }
        await _scanFiles(
          rootPath,
          entity.path,
          depth + 1,
          maxDepth,
          out,
          seenPaths,
        );
      } else if (entity is File) {
        final lowerPath = entity.path.toLowerCase();
        if (!seenPaths.add(lowerPath)) continue;

        final ext = _extensionOf(name);
        final parentDir =
            entity.path
                .split(Platform.pathSeparator)
                .reversed
                .skip(1)
                .firstOrNull ??
            '';

        out.add(
          _IndexedEntry(
            name: name,
            path: entity.path,
            isFile: true,
            isImage: _imageExtensions.contains(ext),
            keywords: [name, _stripExtension(name), ext, parentDir],
            icon: _iconForExt(ext),
            iconBg: _iconColorForExt(ext),
            iconPath: ext == 'lnk' ? entity.path : null,
            subtitle: parentDir,
          ),
        );
      }
    }
  }

  /// 取文件扩展名（小写，不含点）
  static String _extensionOf(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return '';
    return fileName.substring(dot + 1).toLowerCase();
  }

  static const Set<String> _imageExtensions = {
    'jpg',
    'jpeg',
    'png',
    'gif',
    'bmp',
    'webp',
    'heic',
    'avif',
  };

  static String _stripExtension(String fileName) {
    final dot = fileName.lastIndexOf('.');
    return dot < 0 ? fileName : fileName.substring(0, dot);
  }

  /// 按扩展名返回文件图标
  static IconData _iconForExt(String ext) {
    switch (ext) {
      case 'doc':
      case 'docx':
      case 'rtf':
      case 'odt':
        return Icons.description;
      case 'xls':
      case 'xlsx':
      case 'csv':
      case 'ods':
        return Icons.table_chart;
      case 'ppt':
      case 'pptx':
      case 'key':
        return Icons.slideshow;
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'txt':
      case 'md':
      case 'log':
        return Icons.text_snippet;
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
      case 'bmp':
      case 'webp':
      case 'svg':
      case 'heic':
        return Icons.image;
      case 'mp4':
      case 'avi':
      case 'mkv':
      case 'mov':
      case 'wmv':
      case 'flv':
        return Icons.movie;
      case 'mp3':
      case 'wav':
      case 'flac':
      case 'aac':
      case 'ogg':
        return Icons.music_note;
      case 'zip':
      case 'rar':
      case '7z':
      case 'tar':
      case 'gz':
        return Icons.folder_zip;
      case 'exe':
      case 'msi':
      case 'bat':
      case 'cmd':
        return Icons.settings_applications;
      case 'dart':
      case 'js':
      case 'ts':
      case 'py':
      case 'java':
      case 'cpp':
      case 'c':
      case 'h':
      case 'html':
      case 'css':
      case 'json':
      case 'xml':
      case 'yaml':
      case 'yml':
        return Icons.code;
      case 'lnk':
        return Icons.link;
      default:
        return Icons.insert_drive_file;
    }
  }

  static Color _iconColorForExt(String ext) {
    switch (ext) {
      case 'pdf':
        return const Color(0xFFEF5350);
      case 'doc':
      case 'docx':
      case 'rtf':
      case 'odt':
        return const Color(0xFF4285F4);
      case 'xls':
      case 'xlsx':
      case 'csv':
      case 'ods':
        return const Color(0xFF34A853);
      case 'ppt':
      case 'pptx':
      case 'key':
        return const Color(0xFFFF7043);
      case 'txt':
      case 'md':
      case 'log':
        return const Color(0xFF78909C);
      case 'mp3':
      case 'wav':
      case 'flac':
      case 'aac':
      case 'ogg':
        return const Color(0xFFAB47BC);
      case 'mp4':
      case 'avi':
      case 'mkv':
      case 'mov':
      case 'wmv':
      case 'flv':
        return const Color(0xFFEC407A);
      case 'zip':
      case 'rar':
      case '7z':
      case 'tar':
      case 'gz':
        return const Color(0xFFF9A825);
      case 'exe':
      case 'msi':
      case 'bat':
      case 'cmd':
        return const Color(0xFF3949AB);
      case 'dart':
      case 'js':
      case 'ts':
      case 'py':
      case 'java':
      case 'cpp':
      case 'c':
      case 'h':
      case 'html':
      case 'css':
      case 'json':
      case 'xml':
      case 'yaml':
      case 'yml':
        return const Color(0xFF00ACC1);
      default:
        return const Color(0xFF90A4AE);
    }
  }

  @override
  List<SearchItem> search(String keyword) {
    final kw = keyword.trim().toLowerCase();
    if (kw.isEmpty) return [];

    final results = <SearchItem>[];
    for (final entry in _index) {
      bool matched =
          entry.name.toLowerCase().contains(kw) ||
          entry.keywords.any((k) => k.toLowerCase().contains(kw));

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
        results.add(_toSearchItem(entry));
      }
    }
    return results;
  }

  @override
  Future<void> activate(SearchItem item) async {
    final path = item.target ?? '';
    if (path.isEmpty) return;
    try {
      if (item.metadata?['isFile'] == true) {
        // 文件：用默认程序打开
        final file = File(path);
        if (await file.exists()) {
          await Process.start('explorer.exe', [path]);
        }
      } else {
        // 文件夹：在资源管理器中打开
        final dir = Directory(path);
        if (await dir.exists()) {
          await Process.start('explorer.exe', [path]);
        }
      }
    } catch (_) {
      // 打开失败静默处理
    }
  }

  @override
  List<SearchItem> get indexedItems =>
      _index.map(_toSearchItem).toList(growable: false);

  SearchItem _toSearchItem(_IndexedEntry entry) {
    return SearchItem(
      id: 'folder:${entry.path}',
      title: entry.name,
      subtitle: entry.subtitle,
      category: SearchCategory.folder,
      icon: entry.icon,
      iconBg: entry.iconBg,
      iconPath: entry.iconPath,
      target: entry.path,
      metadata: {
        'isFile': entry.isFile,
        'isRoot': entry.isRoot,
        'isImage': entry.isImage,
      },
      searchTags: [
        entry.name.toLowerCase(),
        ...entry.keywords.map((k) => k.toLowerCase()),
        if (entry.pinyinInitials.isNotEmpty) entry.pinyinInitials,
        if (entry.pinyinFull.isNotEmpty) entry.pinyinFull,
      ],
    );
  }
}

/// 根目录（用户文件夹）
class _RootDir {
  final String path;
  final String label;
  final int? maxDepth;

  const _RootDir({required this.path, required this.label, this.maxDepth});
}

/// 索引条目（文件夹或文件）
class _IndexedEntry {
  final String name;
  final String path;
  final bool isFile;
  final bool isImage;
  final bool isRoot;
  final List<String> keywords;
  final IconData icon;
  final Color? iconBg;
  final String? iconPath;
  final String subtitle;
  final String pinyinInitials;
  final String pinyinFull;

  _IndexedEntry({
    required this.name,
    required this.path,
    required this.isFile,
    this.isImage = false,
    this.isRoot = false,
    required this.keywords,
    required this.icon,
    this.iconBg,
    this.iconPath,
    required this.subtitle,
  }) : pinyinInitials = PinyinHelper.getShortPinyin(name).toLowerCase(),
       pinyinFull = PinyinHelper.getPinyin(
         name,
         format: PinyinFormat.WITHOUT_TONE,
       ).replaceAll(' ', '').toLowerCase();
}
