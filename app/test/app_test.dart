import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nqder_ai/app/app.dart';
import 'package:nqder_ai/core/data/fixture_repository.dart';

/// Asset loading happens outside the fake clock: wait for real time.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  // Each test loads the fixtures afresh, inside its own real-time window.
  setUp(() => rootBundle.clear());

  testWidgets('starts in French and switches to right-to-left Arabic',
      (tester) async {
    await tester.pumpWidget(NqderApp(
      repository: FixtureRepository(latency: Duration.zero),
    ));
    await settle(tester);
    expect(find.text('Sachez avant d’y aller.'), findsOneWidget);

    await tester.tap(find.byTooltip('Langue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية').last, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('اعرف قبل أن تذهب.'), findsOneWidget);
    final dir =
        Directionality.of(tester.element(find.text('اعرف قبل أن تذهب.')));
    expect(dir, TextDirection.rtl);
  });

  testWidgets('switches to the establishment and moderation modes',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    await tester.pumpWidget(NqderApp(
      repository: FixtureRepository(latency: Duration.zero),
    ));
    await settle(tester);

    // The venue space is behind a sign-in (demo account offline).
    await tester.tap(find.text('Établissement').last);
    await settle(tester);
    expect(find.text('Espace établissement'), findsOneWidget);
    expect(find.text('Mode démo'), findsOneWidget);
    await tester.tap(find.text('Continuer avec le compte de démonstration'));
    await settle(tester);
    expect(find.text('Mon établissement'), findsWidgets);
    expect(find.text('Café Atlas'), findsOneWidget);
    expect(find.text('Nouvelle inspection'), findsOneWidget);

    // Signing in as owner does not open the moderation space.
    await tester.tap(find.text('Modération').last);
    await settle(tester);
    expect(find.text('Espace modération'), findsOneWidget);
    await tester.tap(find.text('Continuer avec le compte de démonstration'));
    await settle(tester);
    expect(find.text('Preuves à vérifier'), findsOneWidget);

    // Signing out closes it again.
    await tester.tap(find.byTooltip('Se déconnecter'));
    await settle(tester);
    expect(find.text('Espace modération'), findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('large text (200%) lays out without overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(
          size: Size(390, 844), textScaler: TextScaler.linear(2.0)),
      child: NqderApp(repository: FixtureRepository(latency: Duration.zero)),
    ));
    await settle(tester);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(find.text('Trouver des lieux adaptés'), 120,
        scrollable: find.byType(Scrollable).first);
    await settle(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Trouver des lieux adaptés'));
    await settle(tester);
    expect(find.text('Rechercher'), findsWidgets);
    expect(tester.takeException(), isNull);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await settle(tester);

    await tester.tap(find.text('Établissement').last);
    await settle(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Modération').last);
    await settle(tester);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });
}
