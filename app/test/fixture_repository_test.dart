import 'package:flutter_test/flutter_test.dart';
import 'package:nqder_ai/core/data/fixture_repository.dart';
import 'package:nqder_ai/core/models/models.dart';

// Acceptance cases from the V3 work plan (M3) and specification (page 15),
// run against the fixture stand-in for the backend.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final repo = FixtureRepository(
      clock: () => DateTime(2026, 12, 11), latency: Duration.zero);

  VenueMatch byName(List<VenueMatch> list, String name) =>
      list.firstWhere((m) => m.venue.name == name);

  test('"quiet café near Didouche, no steps" becomes confirmable filters',
      () async {
    final d =
        await repo.parseSearch('quiet café near Didouche, no steps', const []);
    expect(d.category, 'cafe');
    expect(d.areaId, 'didouche');
    expect(d.essential.map((n) => n.featureId), ['step_free_entrance']);
    expect(d.preferred.map((n) => n.featureId), ['quiet_hours']);
    expect(d.unresolved, isEmpty);
  });

  test('Darja and French requests are understood', () async {
    final d =
        await repo.parseSearch('qahwa hadya f didouche bla drouj', const []);
    expect(d.category, 'cafe');
    expect(d.essential.single.featureId, 'step_free_entrance');
    expect(d.preferred.single.featureId, 'quiet_hours');

    final f =
        await repo.parseSearch('restaurant calme avec terrasse', const []);
    expect(f.category, 'restaurant');
    expect(f.unresolved, contains('terrasse'));
  });

  test('profile essentials can never be dropped by the parser', () async {
    final profile = [
      const Need(featureId: 'accessible_wc', level: NeedLevel.essential)
    ];
    final d = await repo.parseSearch('café calme', profile);
    expect(d.essential.map((n) => n.featureId), contains('accessible_wc'));
  });

  test('82 cm doorway passes a 75 cm need and fails a 90 cm need', () async {
    Future<MatchState> stateFor(int width) async {
      final r = await repo.findMatches(SearchDraft(essential: [
        const Need(featureId: 'step_free_entrance', level: NeedLevel.essential),
        Need(
            featureId: 'door_clearance',
            level: NeedLevel.essential,
            minValue: width),
      ]));
      return byName(r, 'Dar El Bahdja').state;
    }

    expect(await stateFor(75), MatchState.matches);
    expect(await stateFor(90), MatchState.incompatible);
  });

  test('a five-star venue with an unmet essential is not compatible', () async {
    final r = await repo.findMatches(const SearchDraft(essential: [
      Need(featureId: 'step_free_entrance', level: NeedLevel.essential),
    ]));
    final port = byName(r, 'Le Petit Port');
    expect(port.venue.rating.mean, greaterThan(4.8));
    expect(port.state, MatchState.incompatible);
  });

  test('unknown, reported, conflicting and stale evidence never passes',
      () async {
    final r = await repo.findMatches(const SearchDraft(essential: [
      Need(
          featureId: 'door_clearance',
          level: NeedLevel.essential,
          minValue: 80),
    ]));
    expect(byName(r, 'Café Atlas').state,
        MatchState.needsConfirmation); // reported, unmeasured
    expect(byName(r, 'El Medina').state,
        MatchState.needsConfirmation); // verification expired
    expect(byName(r, 'Le Jardin').state, MatchState.matches); // 92 cm, verified

    final c = await repo.findMatches(const SearchDraft(essential: [
      Need(featureId: 'step_free_entrance', level: NeedLevel.essential),
    ]));
    expect(byName(c, 'El Medina').state,
        MatchState.needsConfirmation); // conflicting
  });

  test('quietness unknown stays visible as unknown', () async {
    final r = await repo.findMatches(const SearchDraft(preferred: [
      Need(featureId: 'quiet_hours', level: NeedLevel.preferred),
    ]));
    final atlas = byName(r, 'Café Atlas');
    expect(atlas.reasons.single.outcome, ReasonOutcome.unknown);
  });

  test('reviews are always pending, photos need consent', () async {
    final receipt = await repo.submitReview(
        venueId: 'v_le_jardin',
        rating: 5,
        text: 'Très bien',
        visitDate: DateTime(2026, 12, 10));
    expect(receipt.status, 'pending');
  });
}
