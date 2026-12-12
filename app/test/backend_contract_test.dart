import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nqder_ai/core/data/remote_repository.dart';
import 'package:nqder_ai/core/models/models.dart';

/// The app's side of the M2 findMatches contract (functions/src/index.ts,
/// matching/engine.ts). The fixture is a real response from the Functions
/// emulator for: door_clearance >= 90 cm (essential), quiet (preferred).
void main() {
  test('quiet_hours is sent as "quiet", never true', () {
    expect(
        const Need(featureId: 'quiet_hours', level: NeedLevel.preferred)
            .toJson(),
        {'feature_id': 'quiet_hours', 'value': 'quiet'});
    expect(
        const Need(
                featureId: 'door_clearance',
                level: NeedLevel.essential,
                minValue: 90)
            .toJson(),
        {'feature_id': 'door_clearance', 'value': 90});
    expect(
        const Need(featureId: 'step_free_entrance', level: NeedLevel.essential)
            .toJson(),
        {'feature_id': 'step_free_entrance', 'value': true});
  });

  test('findMatches response maps to the app models', () {
    final raw = jsonDecode(
        File('test/fixtures/find_matches_response.json').readAsStringSync());
    final results = [
      for (final r in (raw['result']['results'] as List))
        RemoteRepository.matchFromJson(
            RemoteRepository.deep(r) as Map<String, dynamic>),
    ];
    expect(results, hasLength(5));

    final arcades = results.firstWhere((m) => m.venue.id == 'ven_les_arcades');
    expect(arcades.state, MatchState.incompatible);
    final door =
        arcades.reasons.firstWhere((r) => r.featureId == 'door_clearance');
    expect(door.outcome, ReasonOutcome.fail);
    expect(door.essential, isTrue);
    expect(door.required, 90);

    final atlas = results.firstWhere((m) => m.venue.id == 'ven_cafe_atlas');
    expect(atlas.state, MatchState.needsConfirmation);
    expect(atlas.venue.name, 'Café Atlas');
    expect(atlas.venue.features, isNotEmpty);

    final jardin = results.firstWhere((m) => m.venue.id == 'ven_le_jardin');
    final quiet =
        jardin.reasons.firstWhere((r) => r.featureId == 'quiet_hours');
    expect(quiet.essential, isFalse);
    expect(quiet.outcome, ReasonOutcome.pass);
  });
}
