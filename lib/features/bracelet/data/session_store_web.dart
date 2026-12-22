import 'package:food_locker/features/bracelet/data/session_store.dart'
    show SessionStore;
import 'package:food_locker/features/bracelet/data/tracking_session.dart';

SessionStore createSessionStore() => const UnsupportedSessionStore();

/// Where there is no bracelet: holds no sessions and refuses to make any.
class UnsupportedSessionStore implements SessionStore {
  const UnsupportedSessionStore();

  @override
  Future<void> create(TrackingSession session) =>
      throw UnsupportedError('No tracking sessions on this platform');

  @override
  Future<void> appendRows(String id, String rows) async {}

  @override
  Future<void> writeMeta(TrackingSession session) async {}

  @override
  Future<List<TrackingSession>> list() async => const [];

  @override
  Future<String> readImuCsv(String id) async => '';

  @override
  Future<void> delete(String id) async {}
}
