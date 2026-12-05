class SnapshotValidationException implements Exception {
  const SnapshotValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 备份快照格式校验。旧版 version=1 继续兼容，过新的格式拒绝导入。
class BackupSnapshotValidator {
  BackupSnapshotValidator._();

  static const int currentVersion = 3;
  static const int maxImportBytes = 50 * 1024 * 1024;
  static const int maxItemsPerCollection = 100000;

  static Map<String, dynamic> validate(Map<String, dynamic> snapshot) {
    if (snapshot['app'] != null && snapshot['app'] != 'apexfast') {
      throw const SnapshotValidationException('不是 ApexFast 备份文件');
    }
    final version = snapshot['version'] as int? ?? 1;
    if (version < 1 || version > currentVersion) {
      throw SnapshotValidationException('不支持的备份版本：$version');
    }
    final rawPayload = snapshot['data'];
    if (rawPayload is! Map) {
      throw const SnapshotValidationException('备份缺少 data 数据区');
    }
    final payload = Map<String, dynamic>.from(rawPayload);
    for (final key in const [
      'taskCollections',
      'taskGroups',
      'noteCollections',
      'noteGroups',
      'appUsageRecords',
      'clipboardHistory',
      'syncTombstones',
    ]) {
      final value = payload[key];
      if (value != null && value is! List) {
        throw SnapshotValidationException('$key 格式无效');
      }
      if (value is List && value.length > maxItemsPerCollection) {
        throw SnapshotValidationException('$key 条目过多');
      }
    }
    final settings = payload['settings'];
    if (settings != null && settings is! Map) {
      throw const SnapshotValidationException('settings 格式无效');
    }
    return payload;
  }
}
