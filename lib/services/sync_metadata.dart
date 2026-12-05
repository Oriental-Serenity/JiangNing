import '../models/sync_tombstone.dart';
import '../models/task_collection.dart';
import '../models/note_collection.dart';

abstract final class SyncEntityType {
  static const task = 'task';
  static const taskGroup = 'taskGroup';
  static const note = 'note';
  static const noteGroup = 'noteGroup';
}

abstract final class SyncMetadata {
  static SyncTombstone tombstone(
    String syncId,
    String entityType, {
    String? legacyKey,
  }) {
    return SyncTombstone(
      syncId: syncId,
      entityType: entityType,
      deletedAt: DateTime.now().toUtc(),
      legacyKey: legacyKey,
    );
  }

  static String taskLegacyKey(TaskCollection task) =>
      '${task.createdAt.toUtc().toIso8601String()}|${task.title.trim().toLowerCase()}';

  static String noteLegacyKey(NoteCollection note) =>
      '${note.createdAt.toUtc().toIso8601String()}|${note.title.trim().toLowerCase()}';

  static String groupLegacyKey(String name) => name.trim().toLowerCase();
}
