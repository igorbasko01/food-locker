import 'dart:typed_data';

/// Accelerometer scale of the band's fixed ±4 g range, in g per count.
const accelGPerCount = 0.122e-3;

/// Gyroscope scale of the band's fixed ±500 dps range, in deg/s per count.
const gyroDpsPerCount = 17.5e-3;

/// The band's IMU output rate, in samples per second.
const imuRateHz = 52;

/// One IMU sample: acceleration in g and rotation rate in deg/s.
class ImuSample {
  const ImuSample({
    required this.seq,
    required this.ax,
    required this.ay,
    required this.az,
    required this.gx,
    required this.gy,
    required this.gz,
  });

  /// The sample's sequence number since the session started on the band.
  final int seq;
  final double ax, ay, az, gx, gy, gz;
}

/// One notification of the band's IMU data characteristic.
class ImuPacket {
  const ImuPacket({
    required this.firstSeq,
    required this.bandMs,
    required this.receivedMs,
    required this.samples,
  });

  /// Sequence number of the first sample; the rest follow it without gaps.
  final int firstSeq;

  /// The band's `millis()` when it drained these samples from its FIFO.
  final int bandMs;

  /// Phone epoch ms when the packet arrived, on the same clock as bites.
  final int receivedMs;

  final List<ImuSample> samples;
}

/// Parses an IMU data payload: little-endian uint32 first-sample sequence,
/// uint32 band millis, uint8 sample count n, then n samples of six int16 raw
/// counts (ax ay az gx gy gz). Returns null when the length doesn't match n.
ImuPacket? parseImuPacket(List<int> bytes, {required int receivedMs}) {
  if (bytes.length < 9) return null;
  final n = bytes[8] & 0xff;
  if (bytes.length != 9 + n * 12) return null;
  final data = ByteData.sublistView(Uint8List.fromList(bytes));
  final firstSeq = data.getUint32(0, Endian.little);
  final samples = <ImuSample>[
    for (var i = 0; i < n; i++)
      _sample(data, 9 + i * 12, firstSeq + i),
  ];
  return ImuPacket(
    firstSeq: firstSeq,
    bandMs: data.getUint32(4, Endian.little),
    receivedMs: receivedMs,
    samples: samples,
  );
}

ImuSample _sample(ByteData data, int at, int seq) {
  double raw(int k) => data.getInt16(at + k * 2, Endian.little).toDouble();
  return ImuSample(
    seq: seq,
    ax: raw(0) * accelGPerCount,
    ay: raw(1) * accelGPerCount,
    az: raw(2) * accelGPerCount,
    gx: raw(3) * gyroDpsPerCount,
    gy: raw(4) * gyroDpsPerCount,
    gz: raw(5) * gyroDpsPerCount,
  );
}

/// Running counts over an IMU stream: samples, sequence gaps, and the
/// effective rate over the last [window].
class ImuStreamStats {
  ImuStreamStats({this.window = const Duration(seconds: 10)});

  final Duration window;

  int samples = 0;

  /// Breaks in the sequence numbers.
  int gaps = 0;

  /// Samples the breaks skipped over.
  int missingSamples = 0;

  int? lastSeq;
  int? lastReceivedMs;
  int? firstReceivedMs;

  final List<(int, int)> _recent = []; // (receivedMs, samples)

  void add(ImuPacket packet) {
    for (final s in packet.samples) {
      final last = lastSeq;
      if (last != null && s.seq != last + 1) {
        gaps++;
        if (s.seq > last + 1) missingSamples += s.seq - last - 1;
      }
      lastSeq = s.seq;
    }
    samples += packet.samples.length;
    firstReceivedMs ??= packet.receivedMs;
    lastReceivedMs = packet.receivedMs;
    _recent.add((packet.receivedMs, packet.samples.length));
    final cutoff = packet.receivedMs - window.inMilliseconds;
    _recent.removeWhere((r) => r.$1 < cutoff);
  }

  /// Samples per second over the last [window], or over the whole stream if it
  /// is shorter. Null until a second packet arrives.
  double? get effectiveHz {
    if (_recent.length < 2) return null;
    final spanMs = _recent.last.$1 - _recent.first.$1;
    if (spanMs <= 0) return null;
    // The first packet's samples arrived before the span started.
    final counted = _recent.skip(1).fold<int>(0, (sum, r) => sum + r.$2);
    return counted * 1000 / spanMs;
  }
}
