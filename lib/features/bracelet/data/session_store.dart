import 'package:food_locker/features/bracelet/data/session_store_io.dart'
    if (dart.library.js_interop) 'package:food_locker/features/bracelet/data/session_store_web.dart'
    as platform;
import 'package:food_locker/features/bracelet/data/tracking_session.dart';

/// Where tracking sessions live: one folder per session holding
/// `session.json` and `imu.csv`.
abstract interface class SessionStore {
  /// Creates the session's folder, its `session.json` and the `imu.csv` header.
  Future<void> create(TrackingSession session);

  /// Appends [rows] (whole lines) to the session's `imu.csv` and flushes.
  Future<void> appendRows(String id, String rows);

  /// Rewrites the session's `session.json` whole.
  Future<void> writeMeta(TrackingSession session);

  /// Every session, newest first.
  Future<List<TrackingSession>> list();

  Future<String> readImuCsv(String id);

  Future<void> delete(String id);
}

/// The session store for the platform this build targets: files in the app's
/// documents directory on Android, nothing on web.
SessionStore createSessionStore() => platform.createSessionStore();
