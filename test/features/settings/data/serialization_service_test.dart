import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/core/units.dart';
import 'package:food_locker/features/bite/data/bite_analytics.dart';
import 'package:food_locker/features/bite/data/bite_database.dart';
import 'package:food_locker/features/bite/data/bite_repository.dart';
import 'package:food_locker/features/bite/data/drift_bite_repository.dart';
import 'package:food_locker/features/settings/data/backup_format.dart';
import 'package:food_locker/features/settings/data/bite_backup_codec.dart';
import 'package:food_locker/features/settings/data/pacing_config_backup_codec.dart';
import 'package:food_locker/features/settings/data/profile_backup_codec.dart';
import 'package:food_locker/features/settings/data/serialization_service.dart';
import 'package:food_locker/features/settings/data/weight_backup_codec.dart';
import 'package:food_locker/features/weight/data/hive_weight_repository.dart';
import 'package:food_locker/features/weight/data/weight.dart';
import '../../../helpers/test_repositories.dart';

/// A repository that records the order of the mutations it receives, so tests
/// can assert on the clear-then-restore sequence rather than only the end state.
class _RecordingWeightRepository extends HiveWeightRepository {
  final List<String> operations = [];

  _RecordingWeightRepository(super.box);

  @override
  Future<void> clear() async {
    operations.add('clear');
    await super.clear();
  }

  @override
  Future<void> saveWeight(WeightEntry weight) async {
    operations.add('save');
    await super.saveWeight(weight);
  }
}

/// Records the bite mutations a restore performs, so the clear-then-restore
/// sequence and dedup behaviour are assertable without a real Drift store. Only
/// the restore path's methods do anything; the rest aren't exercised here.
class _RecordingBiteRepository implements BiteRepository {
  final List<String> operations = [];
  final List<int> loggedMs = [];
  final List<String> configOperations = [];
  final List<PacingConfig> savedConfigs = [];

  @override
  Future<void> clearBites() async {
    operations.add('clear');
    loggedMs.clear();
  }

  @override
  Future<void> logBite(DateTime at) async {
    operations.add('log');
    loggedMs.add(at.millisecondsSinceEpoch);
  }

  @override
  Future<void> clearPacingConfigs() async {
    configOperations.add('clear');
    savedConfigs.clear();
  }

  @override
  Future<void> setPacingConfig(PacingConfig cfg) async {
    configOperations.add('set');
    savedConfigs.add(cfg);
  }

  @override
  Future<Bite?> lastBite() => throw UnimplementedError();

  @override
  Future<List<Bite>> bitesInRange(DateTime from, DateTime to) =>
      throw UnimplementedError();

  @override
  Future<int> biteCount(DateTime from, DateTime to) =>
      throw UnimplementedError();

  @override
  Future<List<DailyBiteCount>> dailyBiteCounts(DateTime from, DateTime to) =>
      throw UnimplementedError();

  @override
  Future<PacingConfig?> pacingConfigAt(DateTime instant) =>
      throw UnimplementedError();

  @override
  Future<List<PacingConfig>> allPacingConfigs() => throw UnimplementedError();
}

void main() {
  group('SerializationService file name', () {
    test('generateFileName creates timestamped filename', () {
      final timestamp = DateTime(2026, 3, 7, 21, 59, 30);
      final fileName =
          SerializationService.generateFileName(BackupFormat.zip, timestamp);
      expect(fileName, 'food_locker_20260307215930.zip');
    });

    test('generateFileName pads single digit values', () {
      final timestamp = DateTime(2026, 1, 5, 3, 2, 1);
      final fileName =
          SerializationService.generateFileName(BackupFormat.zip, timestamp);
      expect(fileName, 'food_locker_20260105030201.zip');
    });

    test('generateFileName carries the format extension', () {
      final timestamp = DateTime(2026, 3, 7, 21, 59, 30);
      final fileName =
          SerializationService.generateFileName(BackupFormat.text, timestamp);
      expect(fileName, 'food_locker_20260307215930.txt');
    });
  });

  group('SerializationService encodeBackup', () {
    final service = SerializationService();

    List<int> contentOf(Archive archive, String name) =>
        archive.files.firstWhere((f) => f.name == name).content as List<int>;

    test('packs all three datasets into one zip, one file each', () {
      final zip = service.encodeBackup(
        [WeightEntry(date: DateTime(2023, 10, 27), weight: Weight(75.5, MeasurementSystem.metric))],
        [const Bite(id: 1, atMs: 1000)],
        [const PacingConfig(id: 1, effectiveMs: 0, b1S: 15, b2S: 30)],
      );

      final archive = ZipDecoder().decodeBytes(zip);
      final names = archive.files.map((f) => f.name).toSet();
      expect(names, containsAll([
        WeightBackupCodec.weightFileName,
        BiteBackupCodec.biteFileName,
        PacingConfigBackupCodec.pacingConfigFileName,
      ]));
    });

    test('the weight entry stays decodable by WeightBackupCodec', () {
      // Backward compatibility: adding the bite CSV must not disturb the
      // weight restore path, which reads weight.csv out of the same zip.
      final zip = service.encodeBackup(
        [WeightEntry(date: DateTime(2023, 10, 27), weight: Weight(75.5, MeasurementSystem.metric))],
        [const Bite(id: 1, atMs: 1000)],
        const [],
      );

      final weights = const WeightBackupCodec().decode(zip);
      expect(weights.single.weight.value(MeasurementSystem.metric), 75.5);
    });

    test('the bite entry holds the exported at_ms values', () {
      final zip = service.encodeBackup(
        const [],
        [const Bite(id: 1, atMs: 1000), const Bite(id: 2, atMs: 31000)],
        const [],
      );

      final archive = ZipDecoder().decodeBytes(zip);
      final csv = String.fromCharCodes(
        contentOf(archive, BiteBackupCodec.biteFileName),
      );
      expect(csv, contains('1000'));
      expect(csv, contains('31000'));
    });

    test('the pacing-config entry holds the exported version values', () {
      final zip = service.encodeBackup(
        const [],
        const [],
        [
          const PacingConfig(id: 1, effectiveMs: 0, b1S: 15, b2S: 30),
          const PacingConfig(id: 2, effectiveMs: 5000, b1S: 10, b2S: 20),
        ],
      );

      final archive = ZipDecoder().decodeBytes(zip);
      final csv = String.fromCharCodes(
        contentOf(archive, PacingConfigBackupCodec.pacingConfigFileName),
      );
      expect(csv, contains('effective_ms'));
      expect(csv, contains('5000'));
      expect(csv, contains('10'));
      expect(csv, contains('20'));
    });
  });

  group('SerializationService restoreFromBackup', () {
    const codec = WeightBackupCodec();
    final service = SerializationService();

    test('replaces existing weights with the backup contents', () async {
      final repo = await openTestWeightRepository();
      await repo.saveWeight(WeightEntry(date: DateTime(2020, 1, 1), weight: Weight(99.9, MeasurementSystem.metric)));

      final backup = codec.encode([
        WeightEntry(date: DateTime(2023, 10, 27), weight: Weight(75.5, MeasurementSystem.metric)),
        WeightEntry(date: DateTime(2023, 10, 28), weight: Weight(75.0, MeasurementSystem.metric)),
      ]);

      await service.restoreFromBackup(repo, _RecordingBiteRepository(), backup, settingsRepo: await createTestSettingsRepository());

      final restored = repo.getWeightsInRange();
      expect(restored.map((w) => w.weight.value(MeasurementSystem.metric)), containsAll([75.5, 75.0]));
      // The pre-existing weight is gone: the restore is a replace, not a merge.
      expect(restored.any((w) => w.weight.value(MeasurementSystem.metric) == 99.9), isFalse);
      expect(restored, hasLength(2));
    });

    test('clears before restoring any weight', () async {
      final repo = _RecordingWeightRepository(await openTestWeightBox());
      await repo.saveWeight(WeightEntry(date: DateTime(2020, 1, 1), weight: Weight(99.9, MeasurementSystem.metric)));
      repo.operations.clear(); // ignore the setup save

      final backup = codec.encode([
        WeightEntry(date: DateTime(2023, 10, 27), weight: Weight(75.5, MeasurementSystem.metric)),
        WeightEntry(date: DateTime(2023, 10, 28), weight: Weight(75.0, MeasurementSystem.metric)),
      ]);

      await service.restoreFromBackup(repo, _RecordingBiteRepository(), backup, settingsRepo: await createTestSettingsRepository());

      // clear must come first, then one save per restored weight.
      expect(repo.operations, ['clear', 'save', 'save']);
    });

    test('an empty backup clears all existing weights', () async {
      final repo = await openTestWeightRepository();
      await repo.saveWeight(WeightEntry(date: DateTime(2020, 1, 1), weight: Weight(99.9, MeasurementSystem.metric)));

      await service.restoreFromBackup(
        repo,
        _RecordingBiteRepository(),
        codec.encode([]),
        settingsRepo: await createTestSettingsRepository(),
      );

      expect(repo.getWeightsInRange(), isEmpty);
    });

    test('restores bites from a two-store backup, clearing first', () async {
      final biteRepo = _RecordingBiteRepository();
      final backup = service.encodeBackup(
        [WeightEntry(date: DateTime(2023, 10, 27), weight: Weight(75.5, MeasurementSystem.metric))],
        [const Bite(id: 1, atMs: 1000), const Bite(id: 2, atMs: 31000)],
        const [],
      );

      await service.restoreFromBackup(
        await openTestWeightRepository(),
        biteRepo,
        backup,
        settingsRepo: await createTestSettingsRepository(),
      );

      // clear must come first, then one log per restored bite.
      expect(biteRepo.operations, ['clear', 'log', 'log']);
      expect(biteRepo.loggedMs, [1000, 31000]);
    });

    test('dedupes repeated bite instants on import', () async {
      final biteRepo = _RecordingBiteRepository();
      // Two rows share an at_ms — a re-import artifact; only one bite survives.
      final backup = service.encodeBackup(
        const [],
        [const Bite(id: 1, atMs: 1000), const Bite(id: 2, atMs: 1000)],
        const [],
      );

      await service.restoreFromBackup(
        await openTestWeightRepository(),
        biteRepo,
        backup,
        settingsRepo: await createTestSettingsRepository(),
      );

      expect(biteRepo.loggedMs, [1000]);
    });

    test('a present-but-empty bite entry clears existing bites', () async {
      final biteRepo = _RecordingBiteRepository();
      final backup = service.encodeBackup(
        [WeightEntry(date: DateTime(2023, 10, 27), weight: Weight(75.5, MeasurementSystem.metric))],
        const [],
        const [],
      );

      await service.restoreFromBackup(
        await openTestWeightRepository(),
        biteRepo,
        backup,
        settingsRepo: await createTestSettingsRepository(),
      );

      // The bite log is a real (empty) snapshot: cleared, nothing logged.
      expect(biteRepo.operations, ['clear']);
    });

    test('leaves bites untouched for a weight-only (pre-bite) backup', () async {
      final biteRepo = _RecordingBiteRepository();
      // A legacy zip with no bites.csv must not wipe the existing bite log.
      final backup = codec.encode([
        WeightEntry(date: DateTime(2023, 10, 27), weight: Weight(75.5, MeasurementSystem.metric)),
      ]);

      await service.restoreFromBackup(
        await openTestWeightRepository(),
        biteRepo,
        backup,
        settingsRepo: await createTestSettingsRepository(),
      );

      expect(biteRepo.operations, isEmpty);
      // The config history rides on the bite backup's absence too: no entry.
      expect(biteRepo.configOperations, isEmpty);
    });

    test('restores pacing config from a backup, clearing first', () async {
      final biteRepo = _RecordingBiteRepository();
      final backup = service.encodeBackup(
        const [],
        const [],
        [
          const PacingConfig(id: 1, effectiveMs: 0, b1S: 15, b2S: 30),
          const PacingConfig(id: 2, effectiveMs: 5000, b1S: 10, b2S: 20),
        ],
      );

      await service.restoreFromBackup(
        await openTestWeightRepository(),
        biteRepo,
        backup,
        settingsRepo: await createTestSettingsRepository(),
      );

      // clear must come first, then one set per restored version.
      expect(biteRepo.configOperations, ['clear', 'set', 'set']);
      expect(
        biteRepo.savedConfigs.map((c) => c.effectiveMs),
        [0, 5000],
      );
      expect(biteRepo.savedConfigs.map((c) => c.b2S), [30, 20]);
    });

    test('dedupes repeated config versions by effective instant', () async {
      final biteRepo = _RecordingBiteRepository();
      // Two rows share an effective_ms — only the first survives.
      final backup = service.encodeBackup(
        const [],
        const [],
        [
          const PacingConfig(id: 1, effectiveMs: 0, b1S: 15, b2S: 30),
          const PacingConfig(id: 2, effectiveMs: 0, b1S: 10, b2S: 20),
        ],
      );

      await service.restoreFromBackup(
        await openTestWeightRepository(),
        biteRepo,
        backup,
        settingsRepo: await createTestSettingsRepository(),
      );

      expect(biteRepo.savedConfigs, hasLength(1));
      expect(biteRepo.savedConfigs.single.b2S, 30);
    });

    test('leaves pacing config untouched for a pre-config backup', () async {
      final biteRepo = _RecordingBiteRepository();
      // A weight+bite backup with no pacing_config.csv must not wipe the
      // seeded thresholds.
      final archive = Archive()
        ..addFile(
          const WeightBackupCodec().toArchiveFile([
            WeightEntry(date: DateTime(2023, 10, 27), weight: Weight(75.5, MeasurementSystem.metric)),
          ]),
        )
        ..addFile(const BiteBackupCodec().toArchiveFile([]));
      final backup = ZipEncoder().encode(archive);

      await service.restoreFromBackup(
        await openTestWeightRepository(),
        biteRepo,
        backup,
        settingsRepo: await createTestSettingsRepository(),
      );

      expect(biteRepo.configOperations, isEmpty);
    });
  });

  group('SerializationService text backup', () {
    final service = SerializationService();

    List<int> backup(BackupFormat format) => service.encodeBackup(
          [WeightEntry(date: DateTime(2023, 10, 27), weight: Weight(75.5, MeasurementSystem.metric))],
          [const Bite(id: 1, atMs: 1000), const Bite(id: 2, atMs: 2000)],
          [const PacingConfig(id: 1, effectiveMs: 0, b1S: 15, b2S: 30)],
          heightCm: 180,
          format: format,
        );

    test('encodes as text that starts with the text header', () {
      final text = String.fromCharCodes(backup(BackupFormat.text));
      expect(text, startsWith('food_locker backup v1\n[weight.csv]\n'));
    });

    for (final format in BackupFormat.values) {
      test('restores every store from a ${format.name} backup', () async {
        final weightRepo = await openTestWeightRepository();
        final biteRepo = _RecordingBiteRepository();
        final settingsRepo = await createTestSettingsRepository();

        await service.restoreFromBackup(
          weightRepo,
          biteRepo,
          backup(format),
          settingsRepo: settingsRepo,
        );

        expect(weightRepo.getWeightsInRange().single.weight.value(MeasurementSystem.metric), 75.5);
        expect(biteRepo.loggedMs, [1000, 2000]);
        expect(biteRepo.savedConfigs.single.b2S, 30);
        expect(settingsRepo.heightCm, 180);
      });
    }

    test('a weight-only text backup leaves the other stores alone', () async {
      final biteRepo = _RecordingBiteRepository();
      final settingsRepo = await createTestSettingsRepository(heightCm: 170);
      final textOnlyWeights = BackupFormat.text.encode(
        Archive()
          ..addFile(const WeightBackupCodec().toArchiveFile(
            [WeightEntry(date: DateTime(2023, 10, 27), weight: Weight(75.5, MeasurementSystem.metric))],
          )),
      );

      await service.restoreFromBackup(
        await openTestWeightRepository(),
        biteRepo,
        textOnlyWeights,
        settingsRepo: settingsRepo,
      );

      expect(biteRepo.operations, isEmpty);
      expect(biteRepo.configOperations, isEmpty);
      expect(settingsRepo.heightCm, 170);
    });

    test('rejects a file that is neither format before touching a store',
        () async {
      final weightRepo = _RecordingWeightRepository(await openTestWeightBox());

      await expectLater(
        service.restoreFromBackup(
          weightRepo,
          _RecordingBiteRepository(),
          'date,value\n2023-10-27,75.5\n'.codeUnits,
          settingsRepo: await createTestSettingsRepository(),
        ),
        throwsA(anything),
      );
      expect(weightRepo.operations, isEmpty);
    });
  });

  group('SerializationService confirmAndRestore', () {
    final service = SerializationService();

    /// A full backup, so a decline can be shown to spare every store, not just
    /// weights.
    List<int> fullBackup() => service.encodeBackup(
          [WeightEntry(date: DateTime(2023, 10, 27), weight: Weight(75.5, MeasurementSystem.metric))],
          [const Bite(id: 1, atMs: 1000)],
          [const PacingConfig(id: 1, effectiveMs: 0, b1S: 15, b2S: 30)],
        );

    test('leaves every store untouched when the confirmation is declined',
        () async {
      final weightRepo = _RecordingWeightRepository(await openTestWeightBox());
      await weightRepo.saveWeight(WeightEntry(date: DateTime(2020, 1, 1), weight: Weight(99.9, MeasurementSystem.metric)));
      weightRepo.operations.clear(); // ignore the setup save
      final biteRepo = _RecordingBiteRepository();
      var restoreStarted = false;

      final restored = await service.confirmAndRestore(
        weightRepo,
        biteRepo,
        fullBackup(),
        fileName: 'backup.zip',
        onConfirm: (_) async => false,
        onRestoreStart: () => restoreStarted = true,
        settingsRepo: await createTestSettingsRepository(),
      );

      expect(restored, isFalse);
      expect(restoreStarted, isFalse);
      expect(weightRepo.operations, isEmpty);
      expect(biteRepo.operations, isEmpty);
      expect(biteRepo.configOperations, isEmpty);
      expect(weightRepo.getWeightsInRange().single.weight.value(MeasurementSystem.metric), 99.9);
    });

    test('restores when the confirmation is accepted', () async {
      final weightRepo = await openTestWeightRepository();
      await weightRepo.saveWeight(WeightEntry(date: DateTime(2020, 1, 1), weight: Weight(99.9, MeasurementSystem.metric)));
      final biteRepo = _RecordingBiteRepository();
      var restoreStarted = false;

      final restored = await service.confirmAndRestore(
        weightRepo,
        biteRepo,
        fullBackup(),
        fileName: 'backup.zip',
        onConfirm: (_) async => true,
        onRestoreStart: () => restoreStarted = true,
        settingsRepo: await createTestSettingsRepository(),
      );

      expect(restored, isTrue);
      expect(restoreStarted, isTrue);
      expect(weightRepo.getWeightsInRange().single.weight.value(MeasurementSystem.metric), 75.5);
      expect(biteRepo.loggedMs, [1000]);
      expect(biteRepo.savedConfigs, hasLength(1));
    });

    test('asks before touching a store, and names the file it would replace',
        () async {
      final weightRepo = _RecordingWeightRepository(await openTestWeightBox());
      await weightRepo.saveWeight(WeightEntry(date: DateTime(2020, 1, 1), weight: Weight(99.9, MeasurementSystem.metric)));
      weightRepo.operations.clear();
      final asked = <String>[];

      await service.confirmAndRestore(
        weightRepo,
        _RecordingBiteRepository(),
        fullBackup(),
        fileName: 'food_locker_20260101120000.zip',
        onConfirm: (fileName) async {
          asked.add(fileName);
          // Nothing may have been cleared by the time the user is asked.
          expect(weightRepo.operations, isEmpty);
          return true;
        },
        settingsRepo: await createTestSettingsRepository(),
      );

      expect(asked, ['food_locker_20260101120000.zip']);
    });

    test('restores without asking when no confirmation is supplied', () async {
      final weightRepo = await openTestWeightRepository();

      final restored = await service.confirmAndRestore(
        weightRepo,
        _RecordingBiteRepository(),
        fullBackup(),
        fileName: 'backup.zip',
        settingsRepo: await createTestSettingsRepository(),
      );

      expect(restored, isTrue);
      expect(weightRepo.getWeightsInRange().single.weight.value(MeasurementSystem.metric), 75.5);
    });
  });

  group('SerializationService clearAllData', () {
    final service = SerializationService();

    test('empties every dataset and reseeds the default thresholds', () async {
      final weightRepo = _RecordingWeightRepository(await openTestWeightBox());
      await weightRepo.saveWeight(WeightEntry(date: DateTime(2026, 1, 1), weight: Weight(80, MeasurementSystem.metric)));
      final biteRepo = _RecordingBiteRepository();
      await biteRepo.logBite(DateTime(2026, 1, 1, 12));
      await biteRepo.setPacingConfig(
        const PacingConfig(id: 1, effectiveMs: 0, b1S: 40, b2S: 90),
      );
      weightRepo.operations.clear();
      biteRepo.operations.clear();
      biteRepo.configOperations.clear();

      await service.clearAllData(weightRepo, biteRepo, settingsRepo: await createTestSettingsRepository());

      expect(weightRepo.operations, ['clear']);
      expect(weightRepo.getWeightsInRange(), isEmpty);
      expect(biteRepo.operations, ['clear']);
      expect(biteRepo.loggedMs, isEmpty);
      // The retuned version goes with the rest; the default replaces it.
      expect(biteRepo.configOperations, ['clear', 'set']);
      expect(biteRepo.savedConfigs.single.b1S, defaultPacingConfig.b1S);
      expect(biteRepo.savedConfigs.single.b2S, defaultPacingConfig.b2S);
      expect(biteRepo.savedConfigs.single.effectiveMs, 0);
    });

    test('leaves the bite store readable, on the default config', () async {
      final db = BiteDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final biteRepo = DriftBiteRepository(db);
      final weightRepo = await openTestWeightRepository();
      await weightRepo.saveWeight(WeightEntry(date: DateTime(2026, 1, 1), weight: Weight(80, MeasurementSystem.metric)));
      await biteRepo.logBite(DateTime(2026, 1, 1, 12));
      await biteRepo.setPacingConfig(
        const PacingConfig(id: 0, effectiveMs: 1, b1S: 40, b2S: 90),
      );

      await service.clearAllData(weightRepo, biteRepo, settingsRepo: await createTestSettingsRepository());

      expect(weightRepo.getWeightsInRange(), isEmpty);
      expect(
        await biteRepo.bitesInRange(DateTime(2026), DateTime(2027)),
        isEmpty,
      );
      // A fresh install's state: one config version, effective from the epoch.
      final config = await biteRepo.pacingConfigAt(DateTime(2026, 6, 1));
      expect(config, isNotNull);
      expect(config!.b1S, defaultPacingConfig.b1S);
      expect(config.b2S, defaultPacingConfig.b2S);
      expect(await biteRepo.allPacingConfigs(), hasLength(1));
    });
  });

  group('SerializationService profile entry', () {
    final service = SerializationService();

    List<int> backupWithHeight(double? heightCm) => service.encodeBackup(
          [WeightEntry(date: DateTime(2026, 1, 1), weight: Weight(75.5, MeasurementSystem.metric))],
          const [],
          const [],
          heightCm: heightCm,
        );

    test('the exported archive carries the height', () {
      final archive = ZipDecoder().decodeBytes(backupWithHeight(178.5));

      final profile = const ProfileBackupCodec().fromArchive(archive);
      expect(profile, isNotNull);
      expect(profile!.heightCm, 178.5);
    });

    test('a restore replaces the stored height', () async {
      final settingsRepo = await createTestSettingsRepository(heightCm: 165);

      await service.restoreFromBackup(
        await openTestWeightRepository(),
        _RecordingBiteRepository(),
        backupWithHeight(178.5),
        settingsRepo: settingsRepo,
      );

      expect(settingsRepo.heightCm, 178.5);
    });

    test('a backup taken before a height was entered restores as unset',
        () async {
      final settingsRepo = await createTestSettingsRepository(heightCm: 165);

      await service.restoreFromBackup(
        await openTestWeightRepository(),
        _RecordingBiteRepository(),
        backupWithHeight(null),
        settingsRepo: settingsRepo,
      );

      expect(settingsRepo.heightCm, isNull);
    });

    test('an archive without a profile entry leaves the height alone',
        () async {
      final settingsRepo = await createTestSettingsRepository(heightCm: 165);
      // An older backup: weights only, no profile entry to speak of.
      final backup = const WeightBackupCodec()
          .encode([WeightEntry(date: DateTime(2026, 1, 1), weight: Weight(75.5, MeasurementSystem.metric))]);

      await service.restoreFromBackup(
        await openTestWeightRepository(),
        _RecordingBiteRepository(),
        backup,
        settingsRepo: settingsRepo,
      );

      expect(settingsRepo.heightCm, 165);
    });

    test('a clear takes the height with it', () async {
      final settingsRepo = await createTestSettingsRepository(heightCm: 178.5);

      await service.clearAllData(
        await openTestWeightRepository(),
        _RecordingBiteRepository(),
        settingsRepo: settingsRepo,
      );

      expect(settingsRepo.heightCm, isNull);
    });
  });
}
