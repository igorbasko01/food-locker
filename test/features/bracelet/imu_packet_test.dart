import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/features/bracelet/data/imu_packet.dart';

List<int> payload(int firstSeq, int bandMs, List<List<int>> samples) {
  final data = ByteData(9 + samples.length * 12);
  data.setUint32(0, firstSeq, Endian.little);
  data.setUint32(4, bandMs, Endian.little);
  data.setUint8(8, samples.length);
  for (var i = 0; i < samples.length; i++) {
    for (var k = 0; k < 6; k++) {
      data.setInt16(9 + i * 12 + k * 2, samples[i][k], Endian.little);
    }
  }
  return data.buffer.asUint8List();
}

ImuPacket packet(int firstSeq, int n, int receivedMs) => ImuPacket(
      firstSeq: firstSeq,
      bandMs: 0,
      receivedMs: receivedMs,
      samples: [
        for (var i = 0; i < n; i++)
          ImuSample(seq: firstSeq + i, ax: 0, ay: 0, az: 1, gx: 0, gy: 0, gz: 0),
      ],
    );

void main() {
  group('parseImuPacket', () {
    test('reads the header and scales raw counts to g and deg/s', () {
      final p = parseImuPacket(
        payload(1279, 456789, [
          [0, 0, 8197, 0, 0, 0], // ~1 g on z
          [-8197, 100, 0, 1000, -2000, 57],
        ]),
        receivedMs: 1766400000000,
      )!;
      expect(p.firstSeq, 1279);
      expect(p.bandMs, 456789);
      expect(p.receivedMs, 1766400000000);
      expect(p.samples.map((s) => s.seq), [1279, 1280]);
      expect(p.samples[0].az, closeTo(1.0, 0.001));
      expect(p.samples[1].ax, closeTo(-1.0, 0.001));
      expect(p.samples[1].ay, closeTo(0.0122, 1e-6));
      expect(p.samples[1].gx, closeTo(17.5, 1e-9));
      expect(p.samples[1].gy, closeTo(-35.0, 1e-9));
      expect(p.samples[1].gz, closeTo(0.9975, 1e-9));
    });

    test('reads a full 19-sample packet and an empty one', () {
      final full = payload(0, 0, List.generate(19, (i) => [i, 0, 0, 0, 0, 0]));
      expect(full.length, 237);
      expect(parseImuPacket(full, receivedMs: 0)!.samples, hasLength(19));
      expect(parseImuPacket(payload(7, 0, []), receivedMs: 0)!.samples, isEmpty);
    });

    test('rejects malformed payloads', () {
      expect(parseImuPacket([], receivedMs: 0), isNull);
      expect(parseImuPacket(List.filled(8, 0), receivedMs: 0), isNull);
      final one = payload(0, 0, [
        [1, 2, 3, 4, 5, 6]
      ]);
      expect(parseImuPacket(one.sublist(0, one.length - 1), receivedMs: 0), isNull);
      expect(parseImuPacket([...one, 0], receivedMs: 0), isNull);
      final claimsTwo = List<int>.from(one)..[8] = 2;
      expect(parseImuPacket(claimsTwo, receivedMs: 0), isNull);
    });
  });

  group('ImuStreamStats', () {
    test('counts samples, gaps and the samples they skipped', () {
      final stats = ImuStreamStats()
        ..add(packet(0, 5, 1000))
        ..add(packet(5, 5, 1100))
        ..add(packet(13, 5, 1200));
      expect(stats.samples, 15);
      expect(stats.gaps, 1);
      expect(stats.missingSamples, 3);
      expect(stats.lastSeq, 17);
      expect(stats.firstReceivedMs, 1000);
      expect(stats.lastReceivedMs, 1200);
    });

    test('rate covers only the last window', () {
      final stats = ImuStreamStats(window: const Duration(seconds: 1));
      expect(stats.effectiveHz, isNull);
      stats.add(packet(0, 5, 0));
      expect(stats.effectiveHz, isNull);
      // 52 Hz: 5 samples every ~96 ms.
      for (var i = 1; i <= 30; i++) {
        stats.add(packet(i * 5, 5, (i * 5 * 1000 / 52).round()));
      }
      expect(stats.effectiveHz, closeTo(52, 1));
      // A stall: two packets of 5 a second apart.
      final t = (30 * 5 * 1000 / 52).round();
      stats.add(packet(155, 5, t + 1000));
      expect(stats.effectiveHz, closeTo(5, 0.5));
    });
  });
}
