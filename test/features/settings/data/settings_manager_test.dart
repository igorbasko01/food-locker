import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/core/units.dart';
import 'package:food_locker/features/settings/data/preferences_settings_repository.dart';
import 'package:food_locker/features/settings/data/settings_manager.dart';
import 'package:food_locker/features/settings/data/storage_persistence.dart';
import 'package:food_locker/features/settings/data/storage_persistence_io.dart'
    show NativeStoragePersistence;

import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/test_repositories.dart';

/// Answers every request with [granted] and counts how often it was asked.
class _FakeStoragePersistence implements StoragePersistence {
  _FakeStoragePersistence({required this.granted});

  final bool granted;
  int requests = 0;

  StoragePersistenceState get _state => granted
      ? StoragePersistenceState.persisted
      : StoragePersistenceState.notPersisted;

  @override
  Future<StoragePersistenceState> current() async => _state;

  @override
  Future<StoragePersistenceState> request() async {
    requests++;
    return _state;
  }
}

void main() {
  test('an unanswered height reads as null, with no default standing in for it',
      () async {
    final manager = SettingsManager(await createTestSettingsRepository());

    expect(manager.heightCm, isNull);
    expect(manager.measurementSystem, MeasurementSystem.metric);
  });

  test('a stored height is written through and announced', () async {
    final repository = await createTestSettingsRepository();
    final manager = SettingsManager(repository);
    var notifications = 0;
    manager.addListener(() => notifications++);

    await manager.setHeightCm(178.5);

    expect(repository.heightCm, 178.5);
    expect(manager.heightCm, 178.5);
    expect(notifications, 1);
  });

  test('null clears the height back to unanswered', () async {
    final repository = await createTestSettingsRepository(heightCm: 178.5);
    final manager = SettingsManager(repository);

    await manager.setHeightCm(null);

    expect(repository.heightCm, isNull);
    expect(manager.heightCm, isNull);
  });

  test('the measurement system is written through and announced', () async {
    final repository = await createTestSettingsRepository();
    final manager = SettingsManager(repository);
    var notifications = 0;
    manager.addListener(() => notifications++);

    await manager.setMeasurementSystem(MeasurementSystem.imperial);

    expect(repository.measurementSystem, MeasurementSystem.imperial);
    expect(manager.measurementSystem, MeasurementSystem.imperial);
    expect(notifications, 1);
  });

  test('refresh announces a height written behind the manager', () async {
    final repository = await createTestSettingsRepository();
    final manager = SettingsManager(repository);
    var notifications = 0;
    manager.addListener(() => notifications++);

    // Stands in for a restore, which writes through the repository.
    await repository.setHeightCm(180);
    await manager.refresh();

    expect(manager.heightCm, 180);
    expect(notifications, 1);
  });

  group('storage persistence', () {
    test('the first run asks the browser and records the answer', () async {
      final repository = await createTestSettingsRepository();
      final persistence = _FakeStoragePersistence(granted: false);
      final manager = SettingsManager(
        repository,
        storagePersistence: persistence,
      );
      var notifications = 0;
      manager.addListener(() => notifications++);

      await manager.initializeStoragePersistence();

      expect(persistence.requests, 1);
      expect(repository.storagePersistenceGranted, isFalse);
      expect(manager.storagePersistence, StoragePersistenceState.notPersisted);
      expect(notifications, 1);
    });

    test('a later run reads the grant back without asking again', () async {
      final persistence = _FakeStoragePersistence(granted: false);
      final manager = SettingsManager(
        await createTestSettingsRepository(storagePersistenceGranted: false),
        storagePersistence: persistence,
      );

      await manager.initializeStoragePersistence();

      expect(persistence.requests, 0);
      expect(manager.storagePersistence, StoragePersistenceState.notPersisted);
    });

    test('a grant given since the last run is picked up and recorded',
        () async {
      final repository = await createTestSettingsRepository(
        storagePersistenceGranted: false,
      );
      final manager = SettingsManager(
        repository,
        storagePersistence: _FakeStoragePersistence(granted: true),
      );

      await manager.initializeStoragePersistence();

      expect(manager.storagePersistence, StoragePersistenceState.persisted);
      expect(repository.storagePersistenceGranted, isTrue);
    });

    test('asking again records the new answer', () async {
      final repository = await createTestSettingsRepository(
        storagePersistenceGranted: false,
      );
      final persistence = _FakeStoragePersistence(granted: true);
      final manager = SettingsManager(
        repository,
        storagePersistence: persistence,
      );

      await manager.requestStoragePersistence();

      expect(persistence.requests, 1);
      expect(repository.storagePersistenceGranted, isTrue);
      expect(manager.storagePersistence, StoragePersistenceState.persisted);
    });

    test('a native build records nothing and stays not applicable', () async {
      final repository = await createTestSettingsRepository();
      final manager = SettingsManager(
        repository,
        storagePersistence: const NativeStoragePersistence(),
      );

      await manager.initializeStoragePersistence();

      expect(repository.storagePersistenceGranted, isNull);
      expect(manager.storagePersistence, StoragePersistenceState.notApplicable);
    });

    test('the VM build gets the native seam', () async {
      expect(
        await createStoragePersistence().request(),
        StoragePersistenceState.notApplicable,
      );
    });
  });

  group('tutorial', () {
    Future<SettingsManager> freshInstall() async => SettingsManager(
      await createTestSettingsRepository(tutorialSeen: false),
    );

    /// A new manager over the same stored preferences, as after an app restart.
    Future<SettingsManager> restart() async => SettingsManager(
      PreferencesSettingsRepository(await SharedPreferences.getInstance()),
    );

    test('shows on a fresh install', () async {
      final manager = await freshInstall();
      await manager.initializeTutorial(hasExistingData: false);

      expect(manager.showTutorial, isTrue);
    });

    test('shows again after a restart that never closed it', () async {
      final manager = await freshInstall();
      await manager.initializeTutorial(hasExistingData: false);

      final restarted = await restart();
      await restarted.initializeTutorial(hasExistingData: false);

      expect(restarted.showTutorial, isTrue);
    });

    test('is hidden once closed, and the close is announced', () async {
      final manager = await freshInstall();
      var notifications = 0;
      manager.addListener(() => notifications++);

      await manager.markTutorialSeen();

      expect(manager.showTutorial, isFalse);
      expect(notifications, 1);
    });

    test('stays hidden after a restart once closed', () async {
      final manager = await freshInstall();
      await manager.markTutorialSeen();

      final restarted = await restart();
      await restarted.initializeTutorial(hasExistingData: false);

      expect(restarted.showTutorial, isFalse);
    });

    test('is never shown to someone who already has data', () async {
      final manager = await freshInstall();

      await manager.initializeTutorial(hasExistingData: true);

      expect(manager.showTutorial, isFalse);
      expect((await restart()).showTutorial, isFalse);
    });
  });
}
