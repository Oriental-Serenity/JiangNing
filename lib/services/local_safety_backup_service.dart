import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 保存恢复前的本地安全快照，最多保留最近 10 份。
class LocalSafetyBackupService {
  LocalSafetyBackupService._();

  static Future<String> save(Map<String, dynamic> snapshot) async {
    final support = await getApplicationSupportDirectory();
    final directory = Directory(p.join(support.path, 'safety_backups'));
    await directory.create(recursive: true);
    final now = DateTime.now();
    final stamp = now.toIso8601String().replaceAll(RegExp(r'[:.]'), '-');
    final file = File(p.join(directory.path, 'before_restore_$stamp.json'));
    await file.writeAsString(jsonEncode(snapshot), flush: true);
    await _trim(directory);
    return file.path;
  }

  static Future<void> _trim(Directory directory) async {
    final files = await directory
        .list()
        .where((entry) => entry is File && entry.path.endsWith('.json'))
        .cast<File>()
        .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    for (final file in files.skip(10)) {
      try {
        await file.delete();
      } catch (_) {}
    }
  }
}
