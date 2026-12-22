import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/features/bite/data/bite_database.dart';
import 'package:food_locker/features/bracelet/data/imu_packet.dart';
import 'package:food_locker/features/bracelet/data/session_export.dart';
import 'package:food_locker/features/bracelet/data/session_store_io.dart';
import 'package:food_locker/features/bracelet/data/tracking_session.dart';

ImuPacket packet(int firstSeq, int n, {int receivedMs = 1000, int bandMs = 900}) =>
    ImuPacket(
      firstSeq: firstSeq,
      bandMs: bandMs,
      receivedMs: receivedMs,
      samples: [
        for (var i = 0; i < n; i++)
          ImuSample(
            seq: firstSeq + i,
            ax: 0.01234,
            ay: -0.5,
            az: 1.0,
            gx: 12.346,
            gy: -0.004,
            gz: 250,
          ),
      ],
    );

const _session = TrackingSession(
  startedMs: 1766400000000,
  name: 'Lunch with soup',
  notes: 'left wrist',
  endedMs: 1766400600000,
  endedBy: SessionEnd.stopped,
  deviceId: 'AA:BB',
  deviceModel: 'XIAO nRF52840 Sense',
  deviceManufacturer: 'Seeed Studio',
  appVersion: '1.30.0',
  samples: 31200,
  gaps: 1,
  missingSamples: 4,
);

void main() {
  test('session.json round-trips, with ended_by as written on disk', () {
    final json = _session.toJson();
    expect(json['ended_by'], 'stopped');
    expect(json['missing_samples'], 4);
    final back = TrackingSession.fromJson(jsonDecode(jsonEncode(json)));
    expect(back.toJson(), json);
    expect(SessionEnd.fromJson('app_closed'), SessionEnd.appClosed);

    const open = TrackingSession(startedMs: 5, name: 'x');
    final openJson = jsonDecode(jsonEncode(open.toJson()));
    expect(openJson['ended_ms'], isNull);
    expect(TrackingSession.fromJson(openJson).isOpen, isTrue);
  });

  test('csv rows carry both clocks, the seq and fixed decimals', () {
    final rows = imuCsvRows(packet(40, 2)).split('\n');
    expect(rows, hasLength(3));
    expect(rows.last, isEmpty);
    expect(rows[0], '1000,900,40,0.0123,-0.5000,1.0000,12.35,-0.00,250.00');
    expect(rows[1].split(',')[2], '41');
  });

  test('stats recount from the csv and skip a partial last line', () {
    final csv = '$imuCsvHeader\n'
        '${imuCsvRows(packet(0, 5, receivedMs: 1000))}'
        '${imuCsvRows(packet(8, 5, receivedMs: 1100))}'
        '1200,1100,13,0.0';
    final stats = imuCsvStats(csv);
    expect(stats.samples, 10);
    expect(stats.gaps, 1);
    expect(stats.missingSamples, 3);
    expect(stats.lastPhoneMs, 1100);
  });

  test('zip name is the start time and a file-safe name', () {
    expect(sessionZipName(_session), '1766400000000-Lunch_with_soup.zip');
    expect(sessionZipName(const TrackingSession(startedMs: 7, name: ' / ')),
        '7.zip');
  });

  test('export zip holds the metadata, the samples and the bites in the window',
      () {
    final bites = [
      const Bite(id: 1, atMs: 1766399999999), // just before
      const Bite(id: 2, atMs: 1766400000000), // at start
      const Bite(id: 3, atMs: 1766400300000),
      const Bite(id: 4, atMs: 1766400600000), // at end
      const Bite(id: 5, atMs: 1766400600001), // just after
    ];
    const csv = '$imuCsvHeader\n1,2,3,0,0,1,0,0,0\n';
    final zip = ZipDecoder().decodeBytes(buildSessionZip(_session, csv, bites));
    String read(String name) =>
        utf8.decode(zip.findFile(name)!.content as List<int>);
    expect(jsonDecode(read('session.json'))['name'], 'Lunch with soup');
    expect(read('imu.csv'), csv);
    expect(read('bites.csv'), 'at_ms\n1766400000000\n1766400300000\n1766400600000\n');
    expect(sessionBitesCsv(_session, const []), 'at_ms\n');
  });

  group('FileSessionStore', () {
    late Directory root;
    late FileSessionStore store;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('sessions');
      store = FileSessionStore(() async => root);
    });

    tearDown(() => root.delete(recursive: true));

    test('creates, appends, rewrites, lists newest first and deletes', () async {
      const older = TrackingSession(startedMs: 100, name: 'older');
      await store.create(older);
      await store.create(_session);
      await store.appendRows(_session.id, imuCsvRows(packet(0, 2)));
      await store.appendRows(_session.id, imuCsvRows(packet(2, 1)));

      final csv = await store.readImuCsv(_session.id);
      expect(csv.split('\n').first, imuCsvHeader);
      expect(imuCsvStats(csv).samples, 3);

      await store.writeMeta(_session.copyWith(name: 'Renamed'));
      final listed = await store.list();
      expect(listed.map((s) => s.name), ['Renamed', 'older']);
      expect(File('${root.path}/${_session.id}/session.json.tmp').existsSync(),
          isFalse);

      await store.delete(older.id);
      expect((await store.list()).map((s) => s.id), [_session.id]);
    });

    test('lists nothing when the folder does not exist yet', () async {
      final missing = FileSessionStore(
          () async => Directory('${root.path}/not-there'));
      expect(await missing.list(), isEmpty);
    });
  });
}
