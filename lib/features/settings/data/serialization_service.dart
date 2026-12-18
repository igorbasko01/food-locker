import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:food_locker/features/bite/data/bite_database.dart';
import 'package:food_locker/features/bite/data/bite_repository.dart';
import 'package:food_locker/features/settings/data/backup_file_sink.dart';
import 'package:food_locker/features/settings/data/backup_format.dart';
import 'package:food_locker/features/settings/data/bite_backup_codec.dart';
import 'package:food_locker/features/settings/data/pacing_config_backup_codec.dart';
import 'package:food_locker/features/settings/data/profile_backup_codec.dart';
import 'package:food_locker/features/settings/data/settings_repository.dart';
import 'package:food_locker/features/settings/data/weight_backup_codec.dart';
import 'package:food_locker/features/weight/data/weight.dart';
import 'package:food_locker/features/weight/data/weight_repository.dart';
import 'package:provider/provider.dart';

/// Asks the user to confirm replacing their data with the backup [fileName].
/// Returning `false` leaves every store untouched.
typedef ConfirmRestore = Future<bool> Function(String fileName);

class SerializationService {
  @visibleForTesting
  static String generateFileName(BackupFormat format, [DateTime? now]) {
    final timestamp = now ?? DateTime.now();
    final formatted = '${timestamp.year}'
        '${timestamp.month.toString().padLeft(2, '0')}'
        '${timestamp.day.toString().padLeft(2, '0')}'
        '${timestamp.hour.toString().padLeft(2, '0')}'
        '${timestamp.minute.toString().padLeft(2, '0')}'
        '${timestamp.second.toString().padLeft(2, '0')}';
    return 'food_locker_$formatted.${format.extension}';
  }

  /// [fileSink] is the only platform-dependent part of the backup path, kept
  /// injectable so export and import stay testable without a share sheet or a
  /// file on disk. It defaults to the current platform's, as does
  /// [exportFormat]; import accepts every [BackupFormat] regardless.
  SerializationService({BackupFileSink? fileSink, BackupFormat? exportFormat})
      : _fileSink = fileSink ?? createBackupFileSink(),
        exportFormat = exportFormat ?? BackupFormat.platformDefault;

  final BackupFileSink _fileSink;
  final BackupFormat exportFormat;

  /// Returns whether there was anything to export — `false` means both stores
  /// were empty and no file was produced, which callers must not report as a
  /// completed export.
  ///
  /// [onShareReady] fires once the zip is handed to the platform and before
  /// any share sheet opens, so callers can clear progress indication before the
  /// sheet covers it.
  Future<bool> exportData(BuildContext context, {VoidCallback? onShareReady}) async {
    final weightRepo = context.read<WeightRepository>();
    final biteRepo = context.read<BiteRepository>();
    final settingsRepo = context.read<SettingsRepository>();

    final weights = weightRepo.getWeightsInRange();
    final bites = await _allBites(biteRepo);
    // A height is something the user entered, so it counts as data worth
    // exporting on its own — unlike the pacing thresholds, which are seeded.
    final heightCm = settingsRepo.heightCm;

    if (weights.isEmpty && bites.isEmpty && heightCm == null) return false;

    // Pacing config rides along with real data rather than gating the export:
    // the default is always seeded, so it never on its own makes a backup
    // "non-empty".
    final configs = await biteRepo.allPacingConfigs();

    final data = encodeBackup(
      weights,
      bites,
      configs,
      heightCm: heightCm,
      format: exportFormat,
    );

    await _fileSink.save(
      generateFileName(exportFormat),
      data,
      onReady: onShareReady,
    );
    return true;
  }

  /// Packs every dataset into a single backup in [format] — weights, bites,
  /// the pacing-config history, and the profile. Each dataset owns its own codec;
  /// the coordination — one archive, one file per dataset — lives here so a
  /// single export call spans every store.
  @visibleForTesting
  List<int> encodeBackup(
    List<WeightEntry> weights,
    List<Bite> bites,
    List<PacingConfig> configs, {
    double? heightCm,
    BackupFormat format = BackupFormat.zip,
  }) {
    final archive = Archive()
      ..addFile(const WeightBackupCodec().toArchiveFile(weights))
      ..addFile(const BiteBackupCodec().toArchiveFile(bites))
      ..addFile(const PacingConfigBackupCodec().toArchiveFile(configs))
      ..addFile(const ProfileBackupCodec().toArchiveFile(heightCm));
    return format.encode(archive);
  }

  /// Every logged bite, read through the repository seam. The bite interface
  /// exposes ranges rather than a bulk getter, so a full-history export is a
  /// range from the epoch to a far-future bound (half-open, so the upper bound
  /// stays safely past any real timestamp).
  Future<List<Bite>> _allBites(BiteRepository biteRepo) {
    return biteRepo.bitesInRange(
      DateTime.fromMillisecondsSinceEpoch(0),
      DateTime.utc(9999),
    );
  }

  /// Returns whether a backup was actually restored — `false` means the file
  /// picker was dismissed or [onConfirm] declined, neither of which callers
  /// may report as an import.
  ///
  /// [onConfirm] gates the restore once a file is chosen, so the page can own
  /// the modal; omitting it restores without asking.
  ///
  /// [onRestoreStart] fires once the restore is about to begin, so callers can
  /// show progress without leaving a message on screen while the picker or the
  /// confirmation is still up.
  Future<bool> importData(
    BuildContext context, {
    ConfirmRestore? onConfirm,
    VoidCallback? onRestoreStart,
  }) async {
    final weightRepo = context.read<WeightRepository>();
    final biteRepo = context.read<BiteRepository>();
    final settingsRepo = context.read<SettingsRepository>();

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: BackupFormat.extensions,
    );
    final picked = result?.files.single;
    if (picked == null) return false;

    // Reading the file writes nothing; the gate below is what guards the stores.
    final bytes = await pickedBytes(picked);
    if (bytes == null) return false;

    return confirmAndRestore(
      weightRepo,
      biteRepo,
      bytes,
      settingsRepo: settingsRepo,
      fileName: picked.name,
      onConfirm: onConfirm,
      onRestoreStart: onRestoreStart,
    );
  }

  /// The contents of a picked file, or `null` when the picker supplied no way
  /// to reach them.
  ///
  /// The web picker defaults `withData` to true and the native one to false, so
  /// a browser always fills in [PlatformFile.bytes] and a native pick leaves
  /// them null. Bytes have to be read first rather than second: on web
  /// [PlatformFile.path] is a `blob:` URL, not null, so preferring it would
  /// hand [BackupFileSink.readBytes] something it cannot open.
  @visibleForTesting
  Future<List<int>?> pickedBytes(PlatformFile picked) async {
    final bytes = picked.bytes;
    if (bytes != null) return bytes;

    final path = picked.path;
    if (path == null) return null;
    return _fileSink.readBytes(path);
  }

  /// Gates the destructive [restoreFromBackup] behind [onConfirm], apart from
  /// the picker and file I/O so the decline path stays unit-testable. Declining
  /// returns `false` without touching a store.
  @visibleForTesting
  Future<bool> confirmAndRestore(
    WeightRepository weightRepo,
    BiteRepository biteRepo,
    List<int> backupBytes, {
    required SettingsRepository settingsRepo,
    required String fileName,
    ConfirmRestore? onConfirm,
    VoidCallback? onRestoreStart,
  }) async {
    if (onConfirm != null && !await onConfirm(fileName)) return false;

    onRestoreStart?.call();

    await restoreFromBackup(
      weightRepo,
      biteRepo,
      backupBytes,
      settingsRepo: settingsRepo,
    );
    return true;
  }

  /// Erases every stored dataset — the clear half of [restoreFromBackup] with
  /// nothing restored after it, so a user can start over without reinstalling.
  /// Kept apart from the picker and file I/O so it stays unit-testable.
  ///
  /// The thresholds are seeded back to [defaultPacingConfig] rather than left
  /// absent: the store seeds them only when the database is first opened, so a
  /// clear mid-session would otherwise leave the pacing view with no effective
  /// config until the next app start.
  Future<void> clearAllData(
    WeightRepository weightRepo,
    BiteRepository biteRepo, {
    required SettingsRepository settingsRepo,
  }) async {
    await weightRepo.clear();
    await biteRepo.clearBites();
    await biteRepo.clearPacingConfigs();
    await biteRepo.setPacingConfig(defaultPacingConfig);
    // Back to unanswered rather than to a default body.
    await settingsRepo.setHeightCm(null);
  }

  /// Replaces every store's contents with a backup in any [BackupFormat] — the
  /// destructive core of [importData], kept separate from the file-picker and
  /// file-I/O plumbing so the clear-then-restore path stays unit-testable.
  ///
  /// The single decode is where the stores are coordinated: weights, bites and
  /// the profile are restored from the same archive. Weights are always
  /// replaced; bites, the pacing config and the profile are replaced only when
  /// the archive actually carries their entry, so restoring an older
  /// weight-only backup leaves them alone rather than wiping them.

  Future<void> restoreFromBackup(
    WeightRepository weightRepo,
    BiteRepository biteRepo,
    List<int> backupBytes, {
    required SettingsRepository settingsRepo,
  }) async {
    final archive = BackupFormat.decode(backupBytes);

    final weights = const WeightBackupCodec().fromArchive(archive);
    await weightRepo.clear();
    for (final weight in weights) {
      await weightRepo.saveWeight(weight);
    }

    final bites = const BiteBackupCodec().fromArchive(archive);
    if (bites != null) {
      await biteRepo.clearBites();
      final seen = <int>{};
      for (final at in bites) {
        // Dedupe by instant so a backup with repeated rows — or a re-import of
        // the same file — never double-logs a bite.
        if (seen.add(at.millisecondsSinceEpoch)) {
          await biteRepo.logBite(at);
        }
      }
    }

    final configs = const PacingConfigBackupCodec().fromArchive(archive);
    if (configs != null) {
      // Same null-vs-empty contract as bites: a pre-config (older) backup has
      // no entry and leaves the seeded thresholds alone; a present entry is a
      // full snapshot and replaces the history. Dedupe by effective instant,
      // which keys a version.
      await biteRepo.clearPacingConfigs();
      final seen = <int>{};
      for (final cfg in configs) {
        if (seen.add(cfg.effectiveMs)) {
          await biteRepo.setPacingConfig(cfg);
        }
      }
    }

    final profile = const ProfileBackupCodec().fromArchive(archive);
    if (profile != null) {
      // A present entry is a full snapshot, so a backup taken before a height
      // was entered restores the unanswered state rather than keeping this
      // device's.
      await settingsRepo.setHeightCm(profile.heightCm);
    }
  }
}
