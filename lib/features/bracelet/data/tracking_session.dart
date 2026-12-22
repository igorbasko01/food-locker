import 'package:food_locker/features/bracelet/data/imu_packet.dart';

/// Why a tracking session ended.
enum SessionEnd {
  stopped('stopped'),
  disconnected('disconnected'),
  appClosed('app_closed');

  const SessionEnd(this.json);

  final String json;

  static SessionEnd? fromJson(Object? value) {
    for (final e in values) {
      if (e.json == value) return e;
    }
    return null;
  }
}

/// One recorded stretch of the bracelet's IMU stream: what `session.json`
/// holds. The samples themselves live in the session's `imu.csv`.
class TrackingSession {
  const TrackingSession({
    required this.startedMs,
    required this.name,
    this.notes = '',
    this.endedMs,
    this.endedBy,
    this.deviceId,
    this.deviceModel,
    this.deviceManufacturer,
    this.appVersion,
    this.samples = 0,
    this.gaps = 0,
    this.missingSamples = 0,
  });

  /// Phone epoch ms the session started; also its folder name.
  final int startedMs;
  final String name;
  final String notes;
  final int? endedMs;
  final SessionEnd? endedBy;
  final String? deviceId;
  final String? deviceModel;
  final String? deviceManufacturer;
  final String? appVersion;
  final int samples;
  final int gaps;
  final int missingSamples;

  String get id => '$startedMs';

  bool get isOpen => endedMs == null;

  Duration get duration =>
      Duration(milliseconds: (endedMs ?? startedMs) - startedMs);

  TrackingSession copyWith({
    String? name,
    String? notes,
    int? endedMs,
    SessionEnd? endedBy,
    int? samples,
    int? gaps,
    int? missingSamples,
  }) =>
      TrackingSession(
        startedMs: startedMs,
        name: name ?? this.name,
        notes: notes ?? this.notes,
        endedMs: endedMs ?? this.endedMs,
        endedBy: endedBy ?? this.endedBy,
        deviceId: deviceId,
        deviceModel: deviceModel,
        deviceManufacturer: deviceManufacturer,
        appVersion: appVersion,
        samples: samples ?? this.samples,
        gaps: gaps ?? this.gaps,
        missingSamples: missingSamples ?? this.missingSamples,
      );

  /// The session ended at [endedMs] for [endedBy], with [stats] as its counts.
  TrackingSession ended(int endedMs, SessionEnd endedBy, SessionStats stats) =>
      copyWith(
        endedMs: endedMs,
        endedBy: endedBy,
        samples: stats.samples,
        gaps: stats.gaps,
        missingSamples: stats.missingSamples,
      );

  Map<String, Object?> toJson() => {
        'name': name,
        'notes': notes,
        'started_ms': startedMs,
        'ended_ms': endedMs,
        'ended_by': endedBy?.json,
        'device_id': deviceId,
        'device_model': deviceModel,
        'device_manufacturer': deviceManufacturer,
        'app_version': appVersion,
        'samples': samples,
        'gaps': gaps,
        'missing_samples': missingSamples,
      };

  factory TrackingSession.fromJson(Map<String, Object?> json) =>
      TrackingSession(
        startedMs: (json['started_ms'] as num).toInt(),
        name: json['name'] as String? ?? '',
        notes: json['notes'] as String? ?? '',
        endedMs: (json['ended_ms'] as num?)?.toInt(),
        endedBy: SessionEnd.fromJson(json['ended_by']),
        deviceId: json['device_id'] as String?,
        deviceModel: json['device_model'] as String?,
        deviceManufacturer: json['device_manufacturer'] as String?,
        appVersion: json['app_version'] as String?,
        samples: (json['samples'] as num?)?.toInt() ?? 0,
        gaps: (json['gaps'] as num?)?.toInt() ?? 0,
        missingSamples: (json['missing_samples'] as num?)?.toInt() ?? 0,
      );
}

/// What a session's `imu.csv` and `session.json` stats count.
class SessionStats {
  int samples = 0;
  int gaps = 0;
  int missingSamples = 0;
  int? lastSeq;
  int? lastPhoneMs;

  void addSeq(int seq, int phoneMs) {
    final last = lastSeq;
    if (last != null && seq != last + 1) {
      gaps++;
      if (seq > last + 1) missingSamples += seq - last - 1;
    }
    lastSeq = seq;
    lastPhoneMs = phoneMs;
    samples++;
  }
}

const imuCsvHeader = 'phone_ms,band_ms,seq,ax,ay,az,gx,gy,gz';

/// [packet] as `imu.csv` rows, one per sample, each ending in a newline.
/// Accel in g with 4 decimals and gyro in deg/s with 2, as `firmware/imu`.
String imuCsvRows(ImuPacket packet) {
  final b = StringBuffer();
  for (final s in packet.samples) {
    b
      ..write(packet.receivedMs)
      ..write(',')
      ..write(packet.bandMs)
      ..write(',')
      ..write(s.seq)
      ..write(',')
      ..write(s.ax.toStringAsFixed(4))
      ..write(',')
      ..write(s.ay.toStringAsFixed(4))
      ..write(',')
      ..write(s.az.toStringAsFixed(4))
      ..write(',')
      ..write(s.gx.toStringAsFixed(2))
      ..write(',')
      ..write(s.gy.toStringAsFixed(2))
      ..write(',')
      ..write(s.gz.toStringAsFixed(2))
      ..write('\n');
  }
  return b.toString();
}

/// Recounts [csv]'s stats from its complete rows, skipping the header and a
/// partial last line that a killed app can leave behind.
SessionStats imuCsvStats(String csv) {
  final stats = SessionStats();
  for (final line in csv.split('\n')) {
    final parts = line.split(',');
    if (parts.length != 9) continue;
    final phoneMs = int.tryParse(parts[0]);
    final seq = int.tryParse(parts[2]);
    if (phoneMs == null || seq == null) continue;
    if (parts.skip(3).any((p) => double.tryParse(p) == null)) continue;
    stats.addSeq(seq, phoneMs);
  }
  return stats;
}
