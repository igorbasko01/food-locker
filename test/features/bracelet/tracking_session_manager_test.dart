import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/features/bite/data/bite_database.dart';
import 'package:food_locker/features/bite/data/drift_bite_repository.dart';
import 'package:food_locker/features/bracelet/data/bracelet_connection.dart';
import 'package:food_locker/features/bracelet/data/bracelet_manager.dart';
import 'package:food_locker/features/bracelet/data/imu_packet.dart';
import 'package:food_locker/features/bracelet/data/session_store_io.dart';
import 'package:food_locker/features/bracelet/data/tracking_session.dart';
import 'package:food_locker/features/bracelet/data/tracking_session_manager.dart';

import '../../helpers/fake_bracelet_connection.dart';

const _band = BraceletScanResult(id: 'AA:BB', name: 'BaskoBiteTracker', rssi: -60);

ImuPacket packet(int firstSeq, int n, int receivedMs) => ImuPacket(
      firstSeq: firstSeq,
      bandMs: receivedMs - 1766400000000,
      receivedMs: receivedMs,
      samples: [
        for (var i = 0; i < n; i++)
          ImuSample(seq: firstSeq + i, ax: 0, ay: 0, az: 1, gx: 0, gy: 0, gz: 0),
      ],
    );

void main() {
  late Directory root;
  late FileSessionStore store;
  late FakeBraceletConnection connection;
  late BraceletManager bracelet;
  late BiteDatabase db;
  late DriftBiteRepository bites;
  late List<bool> wakelock;
  late int clock;
  late TrackingSessionManager manager;

  TrackingSessionManager build({Duration timeout = const Duration(seconds: 3)}) =>
      TrackingSessionManager(
        connection: connection,
        bracelet: bracelet,
        store: store,
        bites: bites,
        setWakelock: (on) async => wakelock.add(on),
        appVersion: () async => '1.30.0',
        now: () => clock,
        startTimeout: timeout,
      );

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sessions');
    store = FileSessionStore(() async => root);
    connection = FakeBraceletConnection()..found = const [_band];
    bracelet = BraceletManager(connection);
    db = BiteDatabase.forTesting(NativeDatabase.memory());
    bites = DriftBiteRepository(db);
    wakelock = [];
    clock = 1766400000000;
    manager = build();
    await bracelet.connect(_band);
    await pumpEventQueue();
  });

  tearDown(() async {
    manager.dispose();
    bracelet.dispose();
    await db.close();
    await root.delete(recursive: true);
  });

  Future<TrackingSession> stored() async => (await store.list()).single;

  test('records packets to a session and ends it on stop', () async {
    expect(await manager.start(name: 'Lunch', notes: 'left wrist'), isTrue);
    expect(connection.imuControlWrites, [1]);
    expect(connection.highThroughputRequests, [true]);
    expect(wakelock, [true]);
    expect(manager.active!.name, 'Lunch');

    connection
      ..emitImuPacket(packet(0, 5, clock + 100))
      ..emitImuPacket(packet(5, 5, clock + 196))
      ..emitImuPacket(packet(12, 5, clock + 292));
    await pumpEventQueue();
    expect(manager.live.samples, 15);

    clock += 600000;
    await manager.stop();
    expect(connection.imuControlWrites, [1, 0]);
    expect(connection.highThroughputRequests, [true, false]);
    expect(wakelock, [true, false]);
    expect(manager.active, isNull);

    final s = await stored();
    expect(s.endedBy, SessionEnd.stopped);
    expect(s.endedMs, 1766400600000);
    expect((s.samples, s.gaps, s.missingSamples), (15, 1, 2));
    expect(s.deviceId, 'AA:BB');
    expect(s.deviceModel, 'XIAO nRF52840 Sense');
    expect(s.appVersion, '1.30.0');
    expect(imuCsvStats(await store.readImuCsv(s.id)).samples, 15);
    expect(manager.sessions.map((x) => x.id), [s.id]);
  });

  test('a failed start keeps nothing', () async {
    connection.imuStartAnswer = false;
    expect(await manager.start(name: 'Lunch'), isFalse);
    expect(manager.error, SessionError.startFailed);
    expect(manager.active, isNull);
    expect(await store.list(), isEmpty);
    expect(connection.highThroughputRequests, [true, false]);
    expect(wakelock, isEmpty);
  });

  test('no answer within the timeout fails the start too', () async {
    manager.dispose();
    manager = build(timeout: const Duration(milliseconds: 50));
    connection.imuStartAnswer = null;
    expect(await manager.start(name: 'Lunch'), isFalse);
    expect(manager.error, SessionError.startFailed);
    expect(await store.list(), isEmpty);
  });

  test('does not start without a connected bracelet', () async {
    connection.dropLink();
    await pumpEventQueue();
    expect(await manager.start(name: 'Lunch'), isFalse);
    expect(connection.imuControlWrites, isEmpty);
  });

  test('a dropped link ends the session at the last packet', () async {
    await manager.start(name: 'Lunch');
    connection.emitImuPacket(packet(0, 5, clock + 100));
    await pumpEventQueue();
    clock += 50000;
    connection.dropLink();
    // Ending writes files, which takes real time, not just microtasks.
    for (var i = 0; i < 50 && manager.sessions.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }

    final s = await stored();
    expect(s.endedBy, SessionEnd.disconnected);
    expect(s.endedMs, 1766400000100);
    expect(s.samples, 5);
    expect(manager.error, SessionError.disconnected);
    expect(manager.active, isNull);
    expect(wakelock, [true, false]);
  });

  test('on launch, closes a session a killed app left open', () async {
    const open = TrackingSession(startedMs: 1766300000000, name: 'Dinner');
    await store.create(open);
    await store.appendRows(open.id, imuCsvRows(packet(0, 5, 1766300000500)));
    await store.appendRows(
        open.id, '${imuCsvRows(packet(5, 5, 1766300000600))}1766300000700,1,10,0');

    await manager.initialize();
    final s = await stored();
    expect(s.endedBy, SessionEnd.appClosed);
    expect(s.endedMs, 1766300000600);
    expect(s.samples, 10);
    expect(manager.sessions, hasLength(1));
  });

  test('counts and exports the bites in the session window', () async {
    await manager.start(name: 'Lunch');
    await bites.logBite(DateTime.fromMillisecondsSinceEpoch(clock + 30000));
    await bites.logBite(DateTime.fromMillisecondsSinceEpoch(clock + 60000));
    clock += 120000;
    await manager.stop();
    await bites.logBite(DateTime.fromMillisecondsSinceEpoch(clock + 1000));
    await manager.reload();

    final s = manager.sessions.single;
    expect(manager.biteCount(s), 2);
    final zip = ZipDecoder().decodeBytes(await manager.exportZip(s));
    final csv = utf8.decode(zip.findFile('bites.csv')!.content as List<int>);
    expect(csv, 'at_ms\n1766400030000\n1766400060000\n');
  });

  test('renames and deletes a session', () async {
    await manager.start(name: 'Lunch');
    await manager.stop();
    final s = manager.sessions.single;

    await manager.rename(s, name: 'Pasta', notes: 'fork');
    expect(manager.sessions.single.name, 'Pasta');
    expect((await stored()).notes, 'fork');

    await manager.delete(manager.sessions.single);
    expect(manager.sessions, isEmpty);
    expect(await store.list(), isEmpty);
  });
}
