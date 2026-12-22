import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/features/bracelet/data/bracelet_connection.dart';
import 'package:food_locker/features/bracelet/data/bracelet_manager.dart';
import 'package:food_locker/features/bracelet/data/bracelet_status.dart';
import 'package:food_locker/features/bracelet/data/imu_packet.dart';

import '../../helpers/fake_bracelet_connection.dart';

const _band = BraceletScanResult(id: 'AA:BB', name: 'BaskoBiteTracker', rssi: -60);

void main() {
  late FakeBraceletConnection connection;
  late BraceletManager manager;

  setUp(() {
    connection = FakeBraceletConnection()..found = const [_band];
    manager = BraceletManager(connection);
  });

  tearDown(() => manager.dispose());

  Future<void> connect() async {
    await manager.connect(_band);
    await pumpEventQueue();
  }

  test('reports support from the connection', () {
    expect(manager.isSupported, isTrue);
    expect(BraceletManager(FakeBraceletConnection(isSupported: false)).isSupported,
        isFalse);
  });

  test('lists the bracelets a scan finds', () async {
    connection.holdScans = true;
    final done = manager.startScan();
    await pumpEventQueue();
    expect(manager.isScanning, isTrue);
    expect(manager.scanResults, [_band]);

    await connection.finishScan();
    await done;
    expect(manager.isScanning, isFalse);
    expect(manager.hasScanned, isTrue);
  });

  test('a scan that finds nothing ends with no results and no error', () async {
    connection.found = const [];
    await manager.startScan();
    expect(manager.scanResults, isEmpty);
    expect(manager.hasScanned, isTrue);
    expect(manager.error, isNull);
  });

  test('surfaces a denied permission from the scan', () async {
    connection.scanError =
        const BraceletException(BraceletError.permissionDenied);
    await manager.startScan();
    expect(manager.error, BraceletError.permissionDenied);
    expect(manager.isScanning, isFalse);
  });

  test('surfaces Bluetooth being off', () async {
    connection.scanError = const BraceletException(BraceletError.bluetoothOff);
    await manager.startScan();
    expect(manager.error, BraceletError.bluetoothOff);
  });

  test('connecting fills in the device and what it reports', () async {
    await manager.startScan();
    await connect();

    expect(connection.connectedId, 'AA:BB');
    expect(manager.connectionState, BraceletConnectionState.connected);
    expect(manager.isConnected, isTrue);
    expect(manager.deviceName, 'BaskoBiteTracker');
    expect(manager.manufacturer, 'Seeed Studio');
    expect(manager.model, 'XIAO nRF52840 Sense');

    connection
      ..emitBattery(87)
      ..emitCharging(true)
      ..emitStatus(const BraceletStatus(
        uptime: Duration(minutes: 72),
        resetReason: ResetReason.watchdog,
      ));
    await pumpEventQueue();
    expect(manager.batteryPercent, 87);
    expect(manager.isCharging, isTrue);
    expect(manager.uptime, const Duration(minutes: 72));
    expect(manager.resetReason, ResetReason.watchdog);

    connection.emitBattery(86);
    await pumpEventQueue();
    expect(manager.batteryPercent, 86);
  });

  test('a failed connect returns to disconnected with an error', () async {
    connection.connectError =
        const BraceletException(BraceletError.connectionFailed);
    await connect();
    expect(manager.connectionState, BraceletConnectionState.disconnected);
    expect(manager.error, BraceletError.connectionFailed);
    expect(manager.deviceName, isNull);
  });

  test('disconnect drops the link and clears the readings', () async {
    await connect();
    connection.emitBattery(50);
    await pumpEventQueue();

    await manager.disconnect();
    await pumpEventQueue();
    expect(manager.connectionState, BraceletConnectionState.disconnected);
    expect(manager.batteryPercent, isNull);
    expect(manager.deviceName, isNull);
    expect(manager.error, isNull);
  });

  test('shutdown asks the bracelet to power off and ends disconnected',
      () async {
    await connect();
    await manager.shutdown();
    await pumpEventQueue();
    expect(connection.shutdownCount, 1);
    expect(manager.connectionState, BraceletConnectionState.disconnected);
    expect(manager.error, isNull);
  });

  test('an unexpected drop shows as disconnected with connectionLost',
      () async {
    await connect();
    connection.dropLink();
    await pumpEventQueue();
    expect(manager.isConnected, isFalse);
    expect(manager.error, BraceletError.connectionLost);
  });

  test('notifies listeners on state changes', () async {
    var notifications = 0;
    manager.addListener(() => notifications++);
    await connect();
    expect(notifications, greaterThan(0));
  });

  group('IMU stream check', () {
    ImuPacket packet(int firstSeq, int n, int at) => ImuPacket(
          firstSeq: firstSeq,
          bandMs: at,
          receivedMs: at,
          samples: [
            for (var i = 0; i < n; i++)
              ImuSample(seq: firstSeq + i, ax: 0, ay: 0, az: 1, gx: 0, gy: 0, gz: 0),
          ],
        );

    test('remembers the connected bracelet id until it disconnects', () async {
      await connect();
      expect(manager.deviceId, 'AA:BB');
      connection.dropLink();
      await pumpEventQueue();
      expect(manager.deviceId, isNull);
    });

    test('starts the stream, counts packets, then stops it', () async {
      await connect();
      expect(await manager.startImuCheck(), isTrue);
      expect(connection.imuControlWrites, [1]);
      expect(connection.highThroughputRequests, [true]);
      expect(manager.imuCollecting, isTrue);

      connection
        ..emitImuPacket(packet(0, 5, 1000))
        ..emitImuPacket(packet(5, 5, 1096));
      await pumpEventQueue();
      expect(manager.imuCheck!.samples, 10);
      expect(manager.imuCheck!.gaps, 0);

      await manager.stopImuCheck();
      await pumpEventQueue();
      expect(connection.imuControlWrites, [1, 0]);
      expect(connection.highThroughputRequests, [true, false]);
      expect(manager.imuCheck, isNull);
      expect(manager.imuCollecting, isFalse);
    });

    test('ignores packets when no check is running', () async {
      await connect();
      connection.emitImuPacket(packet(0, 5, 1000));
      await pumpEventQueue();
      expect(manager.imuCheck, isNull);
    });

    test('fails when the band reports it did not start', () async {
      connection.imuStartAnswer = false;
      await connect();
      expect(await manager.startImuCheck(), isFalse);
      expect(manager.imuCheck, isNull);
      expect(manager.imuCheckFailed, isTrue);
      expect(connection.highThroughputRequests, [true, false]);
    });

    test('fails when the band never answers', () async {
      manager = BraceletManager(connection,
          imuStartTimeout: const Duration(milliseconds: 50));
      connection.imuStartAnswer = null;
      await connect();
      expect(await manager.startImuCheck(), isFalse);
      expect(manager.imuCheckFailed, isTrue);
    });

    test('does nothing while disconnected', () async {
      expect(await manager.startImuCheck(), isFalse);
      expect(connection.imuControlWrites, isEmpty);
    });

    test('a dropped link ends the check', () async {
      await connect();
      await manager.startImuCheck();
      connection.dropLink();
      await pumpEventQueue();
      expect(manager.imuCheck, isNull);
      expect(manager.imuCollecting, isFalse);
    });
  });
}
