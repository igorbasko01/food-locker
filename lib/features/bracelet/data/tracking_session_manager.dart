import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:food_locker/features/bite/data/bite_repository.dart';
import 'package:food_locker/features/bracelet/data/bracelet_connection.dart';
import 'package:food_locker/features/bracelet/data/bracelet_manager.dart';
import 'package:food_locker/features/bracelet/data/imu_packet.dart';
import 'package:food_locker/features/bracelet/data/session_export.dart';
import 'package:food_locker/features/bracelet/data/session_store.dart';
import 'package:food_locker/features/bracelet/data/tracking_session.dart';

enum SessionError {
  /// The band didn't confirm collection, so nothing was recorded.
  startFailed,

  /// The link dropped and ended the running session.
  disconnected,
}

/// Records the bracelet's IMU stream to files as named tracking sessions.
/// The Bite taps made during a session are its labels; they're read from the
/// bite store at export, so an undone bite never reaches a session.
class TrackingSessionManager extends ChangeNotifier {
  TrackingSessionManager({
    required BraceletConnection connection,
    required BraceletManager bracelet,
    required SessionStore store,
    required BiteRepository bites,
    Future<void> Function(bool on)? setWakelock,
    Future<String?> Function()? appVersion,
    int Function()? now,
    this.startTimeout = const Duration(seconds: 3),
  })  : _connection = connection,
        _bracelet = bracelet,
        _store = store,
        _bites = bites,
        _setWakelock = setWakelock ?? ((_) async {}),
        _appVersion = appVersion ?? (() async => null),
        _now = now ?? (() => DateTime.now().millisecondsSinceEpoch);

  final BraceletConnection _connection;
  final BraceletManager _bracelet;
  final SessionStore _store;
  final BiteRepository _bites;
  final Future<void> Function(bool on) _setWakelock;
  final Future<String?> Function() _appVersion;
  final int Function() _now;
  final Duration startTimeout;

  List<TrackingSession> _sessions = const [];

  /// Ended sessions, newest first.
  List<TrackingSession> get sessions => _sessions;

  Map<String, int> _biteCounts = const {};

  /// Bites in each ended session's window, by session id.
  int biteCount(TrackingSession session) => _biteCounts[session.id] ?? 0;

  TrackingSession? _active;

  /// The session being recorded, if any.
  TrackingSession? get active => _active;

  bool _starting = false;
  bool get isStarting => _starting;

  ImuStreamStats _live = ImuStreamStats();

  /// Live counts for [active].
  ImuStreamStats get live => _live;

  SessionError? _error;

  /// What went wrong last, until [clearError].
  SessionError? get error => _error;

  void clearError() => _error = null;

  final SessionStats _stats = SessionStats();
  final List<StreamSubscription<Object?>> _subscriptions = [];
  Future<void> _writes = Future.value();

  /// Closes any session a killed app left open, then loads the list.
  Future<void> initialize() async {
    for (final s in await _store.list()) {
      if (!s.isOpen) continue;
      final stats = imuCsvStats(await _store.readImuCsv(s.id));
      await _store.writeMeta(
          s.ended(stats.lastPhoneMs ?? s.startedMs, SessionEnd.appClosed, stats));
    }
    await reload();
  }

  Future<void> reload() async {
    final all = await _store.list();
    final ended = [for (final s in all) if (!s.isOpen) s];
    final counts = <String, int>{};
    for (final s in ended) {
      counts[s.id] = await _bites.biteCount(
        DateTime.fromMillisecondsSinceEpoch(s.startedMs),
        DateTime.fromMillisecondsSinceEpoch(s.endedMs! + 1),
      );
    }
    _update(() {
      _sessions = ended;
      _biteCounts = counts;
    });
  }

  /// Starts recording. Returns false, with [error] set, if the band didn't
  /// confirm collection within [startTimeout]; nothing is kept then.
  Future<bool> start({required String name, String notes = ''}) async {
    if (_active != null || _starting || !_bracelet.isConnected) return false;
    _starting = true;
    _error = null;
    final session = TrackingSession(
      startedMs: _now(),
      name: name,
      notes: notes,
      deviceId: _bracelet.deviceId,
      deviceModel: _bracelet.model,
      deviceManufacturer: _bracelet.manufacturer,
      appVersion: await _appVersion(),
    );
    await _store.create(session);
    _stats
      ..samples = 0
      ..gaps = 0
      ..missingSamples = 0
      ..lastSeq = null
      ..lastPhoneMs = null;
    _live = ImuStreamStats();
    _writes = Future.value();
    _update(() => _active = session);

    // Listen before writing, so neither the answer nor early packets are missed.
    final answer = _connection.imuCollecting.first
        .timeout(startTimeout)
        .catchError((Object _) => false);
    _subscriptions
      ..add(_connection.imuPackets.listen(_onPacket))
      ..add(_connection.connectionState.listen((state) {
        if (state == BraceletConnectionState.disconnected) {
          unawaited(_end(SessionEnd.disconnected, lostLink: true));
        }
      }));
    await _connection.setHighThroughput(true);
    bool ok;
    try {
      await _connection.startImu();
      ok = await answer;
    } catch (_) {
      ok = false;
    }
    _starting = false;
    if (!ok || _active == null) {
      await _cancelSubscriptions();
      try {
        await _connection.stopImu();
      } catch (_) {
        // Nothing to stop if the band never started, or the link is gone.
      }
      await _connection.setHighThroughput(false);
      await _writes;
      await _store.delete(session.id);
      _update(() {
        _active = null;
        _error = SessionError.startFailed;
      });
      return false;
    }
    await _setWakelock(true);
    _update(() {});
    return true;
  }

  Future<void> stop() async {
    if (_active == null || _starting) return;
    try {
      await _connection.stopImu();
    } catch (_) {
      // The link may be going down; the session still ends here.
    }
    await _end(SessionEnd.stopped);
  }

  void _onPacket(ImuPacket packet) {
    final session = _active;
    if (session == null) return;
    for (final s in packet.samples) {
      _stats.addSeq(s.seq, packet.receivedMs);
    }
    final rows = imuCsvRows(packet);
    _writes = _writes.then((_) => _store.appendRows(session.id, rows));
    _update(() => _live.add(packet));
  }

  Future<void> _end(SessionEnd how, {bool lostLink = false}) async {
    final session = _active;
    if (session == null) return;
    if (_starting) {
      // A drop during the start: the start path cleans up.
      _active = null;
      return;
    }
    _active = null;
    await _cancelSubscriptions();
    await _writes;
    final endedMs =
        lostLink ? (_stats.lastPhoneMs ?? session.startedMs) : _now();
    await _store.writeMeta(session.ended(endedMs, how, _stats));
    if (!lostLink) await _connection.setHighThroughput(false);
    await _setWakelock(false);
    if (lostLink) _error = SessionError.disconnected;
    await reload();
  }

  Future<void> rename(TrackingSession session,
      {required String name, required String notes}) async {
    await _store.writeMeta(session.copyWith(name: name, notes: notes));
    await reload();
  }

  Future<void> delete(TrackingSession session) async {
    await _store.delete(session.id);
    await reload();
  }

  /// The session's shareable zip: `session.json`, `imu.csv` and `bites.csv`.
  Future<List<int>> exportZip(TrackingSession session) async {
    final csv = await _store.readImuCsv(session.id);
    final end = session.endedMs ?? session.startedMs;
    final bites = await _bites.bitesInRange(
      DateTime.fromMillisecondsSinceEpoch(session.startedMs),
      DateTime.fromMillisecondsSinceEpoch(end + 1),
    );
    return buildSessionZip(session, csv, bites);
  }

  Future<void> _cancelSubscriptions() async {
    final subs = List.of(_subscriptions);
    _subscriptions.clear();
    for (final s in subs) {
      await s.cancel();
    }
  }

  bool _disposed = false;

  void _update(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_cancelSubscriptions());
    super.dispose();
  }
}
