import 'dart:convert';
import 'dart:io';

import 'package:food_locker/features/bracelet/data/session_store.dart'
    show SessionStore;
import 'package:food_locker/features/bracelet/data/tracking_session.dart';
import 'package:path_provider/path_provider.dart';

SessionStore createSessionStore() => FileSessionStore(() async {
      final docs = await getApplicationDocumentsDirectory();
      return Directory('${docs.path}/bracelet_sessions');
    });

/// [SessionStore] on plain files under [root]: `<root>/<started_ms>/`.
class FileSessionStore implements SessionStore {
  FileSessionStore(this._root);

  final Future<Directory> Function() _root;

  Future<Directory> _dir(String id) async => Directory('${(await _root()).path}/$id');

  @override
  Future<void> create(TrackingSession session) async {
    final dir = await _dir(session.id);
    await dir.create(recursive: true);
    await File('${dir.path}/imu.csv')
        .writeAsString('$imuCsvHeader\n', flush: true);
    await writeMeta(session);
  }

  @override
  Future<void> appendRows(String id, String rows) async {
    final dir = await _dir(id);
    await File('${dir.path}/imu.csv')
        .writeAsString(rows, mode: FileMode.append, flush: true);
  }

  @override
  Future<void> writeMeta(TrackingSession session) async {
    final dir = await _dir(session.id);
    final tmp = File('${dir.path}/session.json.tmp');
    await tmp.writeAsString(
      const JsonEncoder.withIndent('  ').convert(session.toJson()),
      flush: true,
    );
    await tmp.rename('${dir.path}/session.json');
  }

  @override
  Future<List<TrackingSession>> list() async {
    final root = await _root();
    if (!await root.exists()) return [];
    final sessions = <TrackingSession>[];
    await for (final entry in root.list()) {
      if (entry is! Directory) continue;
      final meta = File('${entry.path}/session.json');
      if (!await meta.exists()) continue;
      try {
        final json = jsonDecode(await meta.readAsString());
        sessions.add(TrackingSession.fromJson(json as Map<String, Object?>));
      } catch (_) {
        // A damaged session.json; leave the folder for manual recovery.
      }
    }
    sessions.sort((a, b) => b.startedMs.compareTo(a.startedMs));
    return sessions;
  }

  @override
  Future<String> readImuCsv(String id) async {
    final file = File('${(await _dir(id)).path}/imu.csv');
    return await file.exists() ? file.readAsString() : '';
  }

  @override
  Future<void> delete(String id) async {
    final dir = await _dir(id);
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
