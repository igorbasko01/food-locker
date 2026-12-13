import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:food_locker/features/bite/data/bite_database.dart';
import 'package:food_locker/features/bite/data/bite_manager.dart';
import 'package:food_locker/features/bite/data/bite_repository.dart';
import 'package:food_locker/features/bite/data/drift_bite_repository.dart';
import 'package:food_locker/features/bracelet/data/bracelet_connection.dart';
import 'package:food_locker/features/bracelet/data/bracelet_manager.dart';
import 'package:food_locker/features/settings/data/preferences_settings_repository.dart';
import 'package:food_locker/features/settings/data/serialization_service.dart';
import 'package:food_locker/features/settings/data/settings_manager.dart';
import 'package:food_locker/features/settings/data/settings_repository.dart';
import 'package:food_locker/features/weight/data/hive_weight_entry.dart';
import 'package:food_locker/features/weight/data/weight_manager.dart';
import 'package:food_locker/features/weight/data/weight_repository.dart';
import 'package:food_locker/features/weight/data/persistent_weight_repository.dart';
import 'package:food_locker/hive_registrar.g.dart';
import 'package:food_locker/ui/app_shell.dart';
import 'package:food_locker/ui/theme.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  initializeDateFormatting();
  await Hive.initFlutter();
  Hive.registerAdapters();
  final weightBox = await Hive.openBox<HiveWeightEntry>('weights');

  final weightRepository = PersistentWeightRepository(weightBox);

  final weightManager = WeightManager(weightRepository);
  await weightManager.initialize();

  final biteRepository = DriftBiteRepository(BiteDatabase());

  final biteManager = BiteManager(biteRepository);
  await biteManager.initialize();

  final braceletManager = BraceletManager(createBraceletConnection());

  final settingsRepository =
      PreferencesSettingsRepository(await SharedPreferences.getInstance());
  final settingsManager = SettingsManager(settingsRepository);
  await settingsManager.initializeTutorial(
    hasExistingData:
        weightManager.hasAnyWeights ||
        settingsRepository.heightCm != null ||
        await _hasAnyBites(biteRepository),
  );
  // Not awaited: some browsers answer only once the user responds to a prompt.
  unawaited(settingsManager.initializeStoragePersistence());

  runApp(
    MultiProvider(
      providers: [
        Provider<WeightRepository>.value(value: weightRepository),
        Provider<BiteRepository>.value(value: biteRepository),
        Provider<SettingsRepository>.value(value: settingsRepository),
        Provider<SerializationService>(create: (_) => SerializationService()),
        ChangeNotifierProvider<WeightManager>.value(value: weightManager),
        ChangeNotifierProvider<BiteManager>.value(value: biteManager),
        ChangeNotifierProvider<SettingsManager>.value(value: settingsManager),
        ChangeNotifierProvider<BraceletManager>.value(value: braceletManager),
      ],
      child: const MainApp(),
    ),
  );
}

/// False when the bite store can't be read, which the counter reports itself.
Future<bool> _hasAnyBites(BiteRepository repository) async {
  try {
    return await repository.lastBite() != null;
  } catch (_) {
    return false;
  }
}

/// Set by the Build Test APK workflow with `--dart-define=TEST_BUILD=true`.
const bool kIsTestBuild = bool.fromEnvironment('TEST_BUILD');

class MainApp extends StatelessWidget {
  const MainApp({super.key, this.isTestBuild = kIsTestBuild});

  final bool isTestBuild;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FoodLocker',
      theme: appTheme,
      builder: isTestBuild
          ? (context, child) => Banner(
                message: 'TEST',
                location: BannerLocation.topStart,
                child: child!,
              )
          : null,
      home: const AppShell(),
    );
  }
}
