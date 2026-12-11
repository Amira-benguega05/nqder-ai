import 'package:flutter/material.dart';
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
  testWidgets('starts in French and switches to right-to-left Arabic',
      (tester) async {
    await tester.pumpWidget(NqderApp(
      repository: FixtureRepository(latency: Duration.zero),
    ));
    await settle(tester);
    expect(find.text('Mes besoins d’accès'), findsOneWidget);

    await tester.tap(find.byTooltip('Langue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية').last, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('احتياجاتي للوصول'), findsOneWidget);
    final dir =
        Directionality.of(tester.element(find.text('احتياجاتي للوصول')));
    expect(dir, TextDirection.rtl);
  });
}
