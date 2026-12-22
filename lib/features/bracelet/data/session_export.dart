import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:food_locker/features/bite/data/bite_database.dart';
import 'package:food_locker/features/bracelet/data/tracking_session.dart';

/// `<started_ms>-<name>.zip`, with the name made safe for a file system.
String sessionZipName(TrackingSession session) {
  final safe = session.name
      .trim()
      .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return safe.isEmpty
      ? '${session.startedMs}.zip'
      : '${session.startedMs}-$safe.zip';
}

/// The session's labels: `at_ms` of every bite with
/// `started_ms <= at_ms <= ended_ms`, header only when there are none.
String sessionBitesCsv(TrackingSession session, List<Bite> bites) {
  final end = session.endedMs ?? session.startedMs;
  final b = StringBuffer('at_ms\n');
  for (final bite in bites) {
    if (bite.atMs >= session.startedMs && bite.atMs <= end) {
      b.writeln(bite.atMs);
    }
  }
  return b.toString();
}

/// The shared zip: `session.json`, `imu.csv` and `bites.csv`.
List<int> buildSessionZip(
  TrackingSession session,
  String imuCsv,
  List<Bite> bites,
) {
  ArchiveFile text(String name, String content) {
    final bytes = utf8.encode(content);
    return ArchiveFile(name, bytes.length, bytes);
  }

  final archive = Archive()
    ..addFile(text('session.json',
        const JsonEncoder.withIndent('  ').convert(session.toJson())))
    ..addFile(text('imu.csv', imuCsv))
    ..addFile(text('bites.csv', sessionBitesCsv(session, bites)));
  return ZipEncoder().encode(archive);
}
