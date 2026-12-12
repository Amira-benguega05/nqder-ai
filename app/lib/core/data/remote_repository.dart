import 'package:cloud_functions/cloud_functions.dart';

import 'firebase_config.dart';
import 'fixture_repository.dart';
import 'repository.dart';

/// Talks to the M2 callables (functions/src/index.ts, region europe-west1).
///
/// parseSearch always goes to the server (the AI lives there).
/// findMatches goes to the server when REMOTE_MATCHING=true. It stays local
/// by default for now because moderation still runs on local data: until
/// BE-04 writes verified evidence to Firestore (VENUE_SOURCE=firestore), the
/// server cannot see a moderator's approval, and the demo story
/// (82 cm approved, the café now matches) would not update.
/// Everything else (venues, reviews, owner and moderator actions) still
/// comes from FixtureRepository until those callables exist.
class RemoteRepository extends FixtureRepository {
  RemoteRepository({FirebaseFunctions? functions, bool? remoteMatching})
      : _fn = functions ??
            FirebaseFunctions.instanceFor(region: FirebaseConfig.region),
        remoteMatching =
            remoteMatching ?? const bool.fromEnvironment('REMOTE_MATCHING');

  final FirebaseFunctions _fn;
  final bool remoteMatching;

  Future<Map<String, dynamic>> _call(
      String name, Map<String, dynamic> data) async {
    try {
      final res = await _fn
          .httpsCallable(name,
              options:
                  HttpsCallableOptions(timeout: const Duration(seconds: 45)))
          .call(data);
      return Map<String, dynamic>.from(res.data as Map);
    } on FirebaseFunctionsException catch (e) {
      // The backend puts { code, message, retryable } in details.
      final d = e.details is Map
          ? Map<String, dynamic>.from(e.details as Map)
          : const <String, dynamic>{};
      throw ApiError(
        code: (d['code'] as String?) ?? e.code,
        message: (d['message'] as String?) ?? e.message ?? e.code,
        retryable: (d['retryable'] as bool?) ?? true,
      );
    }
  }

  @override
  Future<SearchDraft> parseSearch(String query, List<Need> profile) async {
    final res = await _call('parseSearch', {
      'query': query,
      'profile': [
        for (final n in profile)
          if (n.level != NeedLevel.none)
            {
              'feature_id': n.featureId,
              'level': n.level.name,
              'min_value': n.minValue
            },
      ],
    });
    List<Need> needs(Object? raw, NeedLevel level) => [
          for (final m in (raw as List? ?? const []).cast<Map>())
            Need(
              featureId: m['feature_id'] as String,
              level: level,
              minValue: m['value'] is num ? m['value'] as num : null,
            ),
        ];
    return SearchDraft(
      category: res['category'] as String?,
      areaId: res['area_id'] as String?,
      essential: needs(res['essential'], NeedLevel.essential),
      preferred: needs(res['preferred'], NeedLevel.preferred),
      unresolved: (res['unresolved'] as List? ?? const []).cast<String>(),
    );
  }

  @override
  Future<List<VenueMatch>> findMatches(SearchDraft filters) async {
    if (!remoteMatching) return super.findMatches(filters);
    final res = await _call('findMatches', {
      'category': filters.category,
      'area_id': filters.areaId,
      'essential': [for (final n in filters.essential) n.toJson()],
      'preferred': [for (final n in filters.preferred) n.toJson()],
    });
    return [
      for (final r in (res['results'] as List).cast<Map>())
        matchFromJson(Map<String, dynamic>.from(r)),
    ];
  }

  /// One findMatches result (engine.ts VenueMatch) to the app model.
  static VenueMatch matchFromJson(Map<String, dynamic> r) => VenueMatch(
        venue: Venue.fromJson(deep(r['venue']) as Map<String, dynamic>),
        state: switch (r['state']) {
          'matches' => MatchState.matches,
          'incompatible' => MatchState.incompatible,
          _ => MatchState.needsConfirmation,
        },
        reasons: [
          for (final x in (r['reasons'] as List).cast<Map>())
            MatchReason(
              featureId: x['feature_id'] as String,
              essential: x['essential'] == true,
              outcome: switch (x['outcome']) {
                'pass' => ReasonOutcome.pass,
                'fail' => ReasonOutcome.fail,
                _ => ReasonOutcome.unknown,
              },
              state: EvidenceState.parse(x['state'] as String?),
              value: x['value'],
              unit: x['unit'] as String?,
              required: x['required'] as num?,
            ),
        ],
        preferredSatisfied: (r['preferredSatisfied'] as num?)?.toInt() ?? 0,
      );

  /// Callable results arrive as Map<Object?, Object?>; models expect
  /// Map<String, dynamic> all the way down.
  static Object? deep(Object? v) => switch (v) {
        Map m => {for (final e in m.entries) e.key.toString(): deep(e.value)},
        List l => [for (final x in l) deep(x)],
        _ => v,
      };
}
