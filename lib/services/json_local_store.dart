import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

/// 待办和笔记的全新 JSON 本地存储。
/// 不读取、不迁移旧 Isar 数据；写入使用临时文件替换，避免中断造成半文件。
class JsonLocalStore {
  JsonLocalStore._();
  static final instance = JsonLocalStore._();

  Directory? _directory;
  final _locks = <String, Future<void>>{};

  Future<void> init() async {
    _directory ??= Directory(
      path.join(
        (await getApplicationDocumentsDirectory()).path,
        'apexfast_json',
      ),
    );
    await _directory!.create(recursive: true);
  }

  Future<File> _file(String name) async {
    await init();
    return File(path.join(_directory!.path, name));
  }

  Future<List<Map<String, dynamic>>> readCollection(String name) async {
    final file = await _file(name);
    if (!await file.exists()) return <Map<String, dynamic>>[];
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) return <Map<String, dynamic>>[];
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  Future<void> writeCollection(
    String name,
    List<Map<String, dynamic>> values,
  ) async {
    final previous = _locks[name] ?? Future<void>.value();
    final operation = previous.then((_) async {
      final file = await _file(name);
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(
        const JsonEncoder.withIndent('  ').convert(values),
        flush: true,
      );
      if (await file.exists()) await file.delete();
      await temp.rename(file.path);
    });
    _locks[name] = operation.catchError((_) {});
    await operation;
  }

  Future<void> clearAll() async {
    await init();
    final pending = _locks.values.toList(growable: false);
    if (pending.isNotEmpty) {
      await Future.wait(pending);
    }
    _locks.clear();
    if (await _directory!.exists()) {
      await for (final entity in _directory!.list()) {
        if (entity is File && entity.path.endsWith('.json')) {
          await entity.delete();
        }
      }
    }
  }
}
