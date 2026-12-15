import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/features/bite/data/bite_database.dart';
import 'package:food_locker/features/bite/data/bite_manager.dart';
import 'package:food_locker/features/bite/data/bite_repository.dart';
import 'package:food_locker/features/bite/data/drift_bite_repository.dart';
import 'package:food_locker/features/bracelet/data/bracelet_manager.dart';
import 'package:food_locker/features/settings/data/serialization_service.dart';
import 'package:food_locker/features/settings/data/settings_manager.dart';
import 'package:food_locker/features/settings/data/settings_repository.dart';
import 'package:food_locker/features/weight/data/weight_manager.dart';
import 'package:food_locker/features/weight/data/weight_repository.dart';
import 'package:food_locker/ui/app_shell.dart';
import 'package:food_locker/ui/theme.dart';
import 'package:food_locker/ui/widgets/home_tutorial.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/fake_bracelet_connection.dart';
import '../../helpers/test_repositories.dart';

void main() {
  late BiteDatabase db;

  setUp(() => db = BiteDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<SettingsRepository> pumpShell(
    WidgetTester tester, {
    bool tutorialSeen = false,
    Size size = const Size(412, 915),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final weightRepository = await openTestWeightRepository();
    final weightManager = WeightManager(weightRepository);
    await weightManager.initialize();
    final biteRepository = DriftBiteRepository(db);
    final biteManager = BiteManager(biteRepository);
    await biteManager.initialize();
    addTearDown(biteManager.dispose);
    final settingsRepository = await createTestSettingsRepository(
      tutorialSeen: tutorialSeen,
    );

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
            create: (_) => BraceletManager(FakeBraceletConnection()),
          ),
        ],
        child: MaterialApp(theme: appTheme, home: const AppShell()),
      ),
    );
    await tester.pumpAndSettle();
    return settingsRepository;
  }

  // Matched on the widget, since the tutorial blocks Home's semantics.
  Finder labelled(Pattern label) => find.byWidgetPredicate(
    (w) =>
        w is Semantics &&
        w.properties.label != null &&
        label.allMatches(w.properties.label!).isNotEmpty,
  );

  final card1 = find.text('Weigh in each morning');
  final card2 = find.text('Tap once per bite');
  final card3 = find.text('Watch your week');

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('a fresh install opens on the first card', (tester) async {
    await pumpShell(tester);

    expect(find.byType(HomeTutorial), findsOneWidget);
    expect(card1, findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(labelled('1 of 3'), findsOneWidget);
  });

  testWidgets('nothing shows once the tutorial was seen', (tester) async {
    await pumpShell(tester, tutorialSeen: true);

    expect(find.byType(HomeTutorial), findsNothing);
  });

  testWidgets('Next steps through to a last card with Done and no Skip', (
    tester,
  ) async {
    await pumpShell(tester);

    await tapText(tester, 'Next');
    expect(card2, findsOneWidget);
    expect(labelled('2 of 3'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    await tapText(tester, 'Next');
    expect(card3, findsOneWidget);
    expect(labelled('3 of 3'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(find.text('Skip'), findsNothing);
  });

  testWidgets('Back returns to the previous card, and card 1 has none', (
    tester,
  ) async {
    await pumpShell(tester);
    // Card 1 keeps an unseen Back for spacing, which can't be tapped.
    expect(find.text('Back').hitTestable(), findsNothing);

    await tapText(tester, 'Next');
    await tapText(tester, 'Next');
    expect(card3, findsOneWidget);

    await tapText(tester, 'Back');
    expect(card2, findsOneWidget);
    await tapText(tester, 'Back');
    expect(card1, findsOneWidget);
  });

  testWidgets('swiping moves between cards both ways', (tester) async {
    await pumpShell(tester);

    await tester.fling(card1, const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(card2, findsOneWidget);

    await tester.fling(card2, const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(card3, findsOneWidget);

    await tester.fling(card3, const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(card2, findsOneWidget);
  });

  testWidgets('Skip closes the tutorial and records it as seen', (
    tester,
  ) async {
    final repository = await pumpShell(tester);

    await tapText(tester, 'Skip');

    expect(find.byType(HomeTutorial), findsNothing);
    expect(repository.tutorialSeen, isTrue);
  });

  testWidgets('Done closes the tutorial and records it as seen', (
    tester,
  ) async {
    final repository = await pumpShell(tester);

    await tapText(tester, 'Next');
    await tapText(tester, 'Next');
    expect(repository.tutorialSeen, isFalse);
    await tapText(tester, 'Done');

    expect(find.byType(HomeTutorial), findsNothing);
    expect(repository.tutorialSeen, isTrue);
  });

  testWidgets('each card sits beside the widget it explains', (tester) async {
    await pumpShell(tester);

    final weightButton = tester.getRect(find.text('Log weight').last);
    expect(tester.getTopLeft(card1).dy, greaterThan(weightButton.bottom));

    await tapText(tester, 'Next');
    final biteButton = tester.getRect(labelled(RegExp('^Log a bite')));
    expect(tester.getTopLeft(card2).dy, lessThan(biteButton.top));
  });

  testWidgets('a card stays on screen when Home scrolls its target away', (
    tester,
  ) async {
    // Too short for Home to fit, so the bite button sits below the fold.
    const size = Size(412, 480);
    await pumpShell(tester, size: size);

    for (final card in [card1, card2, card3]) {
      final rect = tester.getRect(
        find.ancestor(of: card, matching: find.byType(Material)).first,
      );
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(size.height));
      await tapText(tester, card == card3 ? 'Done' : 'Next');
    }

    expect(find.byType(HomeTutorial), findsNothing);
  });
}
