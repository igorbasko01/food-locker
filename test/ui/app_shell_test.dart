import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/core/app_updates.dart';
import 'package:food_locker/features/bite/data/bite_analytics.dart';
import 'package:food_locker/features/bite/data/bite_database.dart';
import 'package:food_locker/features/bite/data/bite_manager.dart';
import 'package:food_locker/features/bite/data/bite_repository.dart';
import 'package:food_locker/features/bracelet/data/bracelet_connection.dart';
import 'package:food_locker/features/bracelet/data/bracelet_manager.dart';
import 'package:food_locker/features/settings/data/serialization_service.dart';
import 'package:food_locker/features/settings/data/settings_manager.dart';
import 'package:food_locker/features/settings/data/settings_repository.dart';
import 'package:food_locker/features/weight/data/weight_manager.dart';
import 'package:food_locker/features/weight/data/weight_repository.dart';
import 'package:food_locker/ui/app_shell.dart';
import 'package:provider/provider.dart';
import '../helpers/fake_bracelet_connection.dart';
import '../helpers/test_repositories.dart';

void main() {
  Future<void> pumpShell(
    WidgetTester tester,
    BiteRepository biteRepository, {
    AppUpdates? appUpdates,
    BraceletConnection? braceletConnection,
  }) async {
    final weightRepository = await openTestWeightRepository();
    final weightManager = WeightManager(weightRepository);
    await weightManager.initialize();
    final biteManager = BiteManager(biteRepository);
    final settingsRepository = await createTestSettingsRepository();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<WeightRepository>.value(value: weightRepository),
          Provider<BiteRepository>.value(value: biteRepository),
          Provider<SettingsRepository>.value(value: settingsRepository),
          Provider<SerializationService>(create: (_) => SerializationService()),
          ChangeNotifierProvider<WeightManager>.value(value: weightManager),
          ChangeNotifierProvider<BiteManager>.value(value: biteManager),
          ChangeNotifierProvider<SettingsManager>.value(
            value: SettingsManager(settingsRepository),
          ),
          ChangeNotifierProvider<BraceletManager>(
            create: (_) => BraceletManager(
              braceletConnection ?? FakeBraceletConnection(),
            ),
          ),
        ],
        child: MaterialApp(home: AppShell(appUpdates: appUpdates)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder analyticsButton() => find.widgetWithIcon(IconButton, Icons.bar_chart_rounded);

  testWidgets('analytics button shows only on the Bite tab', (tester) async {
    await pumpShell(tester, _FakeBiteRepository());

    // Home tab (initial): no analytics action.
    expect(analyticsButton(), findsNothing);

    // Weight tab: still no action.
    await tester.tap(find.text('Weight'));
    await tester.pumpAndSettle();
    expect(analyticsButton(), findsNothing);

    // Bite tab: the action appears.
    await tester.tap(find.text('Bite'));
    await tester.pumpAndSettle();
    expect(analyticsButton(), findsOneWidget);

    // Settings tab: gone again.
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(analyticsButton(), findsNothing);
  });

  testWidgets('analytics button opens and pops the analytics page', (tester) async {
    await pumpShell(tester, _FakeBiteRepository());

    await tester.tap(find.text('Bite'));
    await tester.pumpAndSettle();

    await tester.tap(analyticsButton());
    await tester.pumpAndSettle();

    // The self-contained page is on screen with its own app-bar title.
    expect(find.text('Bite Analytics'), findsOneWidget);
    // Empty log → global empty state.
    expect(find.text('No bites logged yet'), findsOneWidget);

    // Back arrow pops the route.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Bite Analytics'), findsNothing);
    expect(analyticsButton(), findsOneWidget);
  });

  group('bracelet button', () {
    Finder braceletIcon() => find.descendant(
          of: find.byTooltip('Bracelet'),
          matching: find.byType(Icon),
        );
    Color? iconColor(WidgetTester tester) =>
        tester.widget<Icon>(braceletIcon()).color;

    testWidgets('shows only on the Bite tab, beside analytics', (tester) async {
      await pumpShell(tester, _FakeBiteRepository());
      expect(find.byTooltip('Bracelet'), findsNothing);

      await tester.tap(find.text('Bite'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Bracelet'), findsOneWidget);
      expect(analyticsButton(), findsOneWidget);
    });

    testWidgets('is absent where bracelets are unsupported', (tester) async {
      await pumpShell(tester, _FakeBiteRepository(),
          braceletConnection: const UnsupportedBraceletConnection());
      await tester.tap(find.text('Bite'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Bracelet'), findsNothing);
      expect(find.byIcon(Icons.bluetooth), findsNothing);
      expect(analyticsButton(), findsOneWidget);
    });

    testWidgets('is gray while disconnected and blue while connected',
        (tester) async {
      final connection = FakeBraceletConnection();
      await pumpShell(tester, _FakeBiteRepository(),
          braceletConnection: connection);
      await tester.tap(find.text('Bite'));
      await tester.pumpAndSettle();
      expect(iconColor(tester), isNull);

      final manager = tester
          .element(find.byType(AppShell))
          .read<BraceletManager>();
      await tester.runAsync(() => manager.connect(const BraceletScanResult(
          id: 'AA:BB', name: 'BaskoBiteTracker', rssi: -60)));
      await tester.pumpAndSettle();
      expect(iconColor(tester), Colors.blue);

      // The band dropping the link on its own turns it gray again.
      connection.dropLink();
      await tester.pumpAndSettle();
      expect(iconColor(tester), isNull);
    });

    testWidgets('opens the bracelet page', (tester) async {
      await pumpShell(tester, _FakeBiteRepository());
      await tester.tap(find.text('Bite'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Bracelet'));
      await tester.pumpAndSettle();
      expect(find.text('Bracelet'), findsOneWidget);
      expect(find.text('Disconnected'), findsOneWidget);
    });
  });

  group('new version', () {
    testWidgets('offers nothing until an update is ready', (tester) async {
      await pumpShell(tester, _FakeBiteRepository(),
          appUpdates: _FakeAppUpdates());
      expect(find.text('A new version is ready'), findsNothing);
    });

    testWidgets('offers a reload once an update is ready', (tester) async {
      final updates = _FakeAppUpdates();
      await pumpShell(tester, _FakeBiteRepository(), appUpdates: updates);

      updates.readyNow();
      await tester.pumpAndSettle();
      expect(find.text('A new version is ready'), findsOneWidget);
      expect(updates.reloads, 0);

      await tester.tap(find.text('Reload'));
      expect(updates.reloads, 1);
    });
  });
}

class _FakeAppUpdates implements AppUpdates {
  final _ready = Completer<void>();
  int reloads = 0;

  void readyNow() => _ready.complete();

  @override
  Future<void> get ready => _ready.future;

  @override
  void reload() => reloads++;
}

/// A minimal in-memory [BiteRepository] for the shell widget test: only
/// [lastBite] drives the analytics page's empty state here.
class _FakeBiteRepository implements BiteRepository {
  _FakeBiteRepository({List<DateTime>? bites}) : _bites = [...?bites];

  final List<DateTime> _bites;

  @override
  Future<void> logBite(DateTime at) async => _bites.add(at);

  @override
  Future<Bite?> lastBite() async => _bites.isEmpty
      ? null
      : Bite(id: _bites.length, atMs: _bites.last.millisecondsSinceEpoch);

  @override
  Future<List<Bite>> bitesInRange(DateTime from, DateTime to) async => [
        for (final at in _bites)
          if (!at.isBefore(from) && at.isBefore(to))
            Bite(id: _bites.indexOf(at) + 1, atMs: at.millisecondsSinceEpoch),
      ];

  @override
  Future<int> biteCount(DateTime from, DateTime to) async =>
      _bites.where((at) => !at.isBefore(from) && at.isBefore(to)).length;

  @override
  Future<List<DailyBiteCount>> dailyBiteCounts(DateTime from, DateTime to) async => [];

  @override
  Future<void> setPacingConfig(PacingConfig cfg) async {}

  @override
  Future<PacingConfig?> pacingConfigAt(DateTime instant) async => null;

  @override
  Future<List<PacingConfig>> allPacingConfigs() async => [];

  @override
  Future<void> clearBites() async => _bites.clear();

  @override
  Future<void> clearPacingConfigs() async {}
}
