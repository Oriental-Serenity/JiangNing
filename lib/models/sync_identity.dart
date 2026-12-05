import 'package:uuid/uuid.dart';

abstract final class SyncIdentity {
  static const Uuid _uuid = Uuid();

  static String create() => _uuid.v4();
}
