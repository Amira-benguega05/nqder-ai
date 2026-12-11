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

    await tester.tap(find.text('Établissement').last);
    await settle(tester);
    expect(find.text('Mon établissement'), findsWidgets);
    expect(find.text('Café Atlas'), findsOneWidget);
    expect(find.text('Nouvelle inspection'), findsOneWidget);
    expect(find.text('Plan d’amélioration'), findsOneWidget);

    await tester.tap(find.text('Modération').last);
    await settle(tester);
    expect(find.text('Preuves à vérifier'), findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });
}
