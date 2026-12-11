import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/models.dart';
import 'repository.dart';

/// Fixture stand-in for the backend, used until M2's callable APIs are live.
///
/// parseSearch and findMatches below only imitate the backend so the screens
/// can be built and demoed offline. The authoritative matching rules live in
/// functions/src/matching (M2). Do not move this logic into widgets.
class FixtureRepository implements NqderRepository {
  FixtureRepository(
      {DateTime Function()? clock,
      this.latency = const Duration(milliseconds: 450)})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Duration latency;

  List<FeatureDef>? _features;
  List<Area>? _areas;
  List<Category>? _categories;
  List<Venue>? _venues;

  Future<void> _load() async {
    if (_venues != null) return;
    final f = jsonDecode(
        await rootBundle.loadString('assets/fixtures/features.json'));
    final a =
        jsonDecode(await rootBundle.loadString('assets/fixtures/areas.json'));
    final v =
        jsonDecode(await rootBundle.loadString('assets/fixtures/venues.json'));
    _features = [for (final x in f['features'] as List) FeatureDef.fromJson(x)];
    _areas = [for (final x in a['areas'] as List) Area.fromJson(x)];
    _categories = [for (final x in a['categories'] as List) Area.fromJson(x)];
    _venues = [for (final x in v['venues'] as List) Venue.fromJson(x)];
  }

  Future<void> _wait() => Future.delayed(latency);

  @override
  Future<List<FeatureDef>> features() async {
    await _load();
    return _features!;
  }

  @override
  Future<List<Area>> areas() async {
    await _load();
    return _areas!;
  }

  @override
  Future<List<Category>> categories() async {
    await _load();
    return _categories!;
  }

  @override
  Future<Venue> venue(String venueId) async {
    await _load();
    await _wait();
    return _venues!.firstWhere(
      (v) => v.id == venueId,
      orElse: () => throw const ApiError(
          code: 'not_found', message: 'Venue not found', retryable: false),
    );
  }

  // ---------------------------------------------------------------- parseSearch

  static const _stepFree = [
    'no steps',
    'no step',
    'step-free',
    'step free',
    'without steps',
    'sans marche',
    'sans marches',
    'sans escalier',
    'plain-pied',
    'plain pied',
    'bla drouj',
    'bla daraj',
    'bla escalier',
    'bla marches',
    'بدون درج',
    'بلا درج',
  ];
  static const _wc = [
    'toilet',
    'toilets',
    'wc',
    'toilettes',
    'twalet',
    'mirhad',
    'مرحاض',
    'دورة مياه'
  ];
  static const _parking = ['parking', 'stationnement', 'موقف'];
  static const _seating = [
    'seating',
    'table accessible',
    'tables accessibles',
    'مقاعد'
  ];
  static const _quiet = [
    'quiet',
    'calme',
    'tranquille',
    'hadi',
    'hadya',
    'hadia',
    'هادئ',
    'هادئة',
    'هدوء'
  ];
  static const _unsupported = [
    'terrasse',
    'terrace',
    'wifi',
    'wi-fi',
    'cheap',
    'pas cher',
    'bon marché',
    'rkhis',
    'vue',
    'view',
    'music',
    'musique',
    'halal',
    'open now',
    'ouvert',
    'رخيص',
    'تراس',
    'واي فاي',
  ];
  static final _doorWidth = RegExp(r'(\d{2,3})\s*cm');
  static final _near = RegExp(
      r'(?:near|près de|pres de|qrib (?:men|l)|قرب|بالقرب من)\s+([\p{L}\-]+)',
      unicode: true);

  bool _has(String q, List<String> words) => words.any(q.contains);

  @override
  Future<SearchDraft> parseSearch(String query, List<Need> profile) async {
    await _load();
    await _wait();
    final q = query.toLowerCase().trim();
    if (q.isEmpty) {
      throw const ApiError(
          code: 'empty_query', message: 'Empty query', retryable: false);
    }

    String? category;
    for (final c in _categories!) {
      if (c.aliases.any(q.contains)) category = c.id;
    }
    String? areaId;
    for (final a in _areas!) {
      if (a.aliases.any(q.contains)) areaId = a.id;
    }

    final essential = <Need>[];
    final preferred = <Need>[];
    void add(List<Need> list, String id, {num? min}) {
      if (list.every((n) => n.featureId != id)) {
        list.add(Need(
            featureId: id,
            level:
                list == essential ? NeedLevel.essential : NeedLevel.preferred,
            minValue: min));
      }
    }

    if (_has(q, _stepFree)) add(essential, 'step_free_entrance');
    if (_has(q, _wc)) add(essential, 'accessible_wc');
    if (_has(q, _parking)) add(essential, 'accessible_parking');
    if (_has(q, _seating)) add(preferred, 'accessible_seating');
    if (_has(q, _quiet)) add(preferred, 'quiet_hours');
    final w = _doorWidth.firstMatch(q);
    if (w != null)
      add(essential, 'door_clearance', min: int.parse(w.group(1)!));

    final unresolved = <String>[
      for (final u in _unsupported)
        if (q.contains(u)) u,
    ];
    final near = _near.firstMatch(q);
    if (near != null && areaId == null) unresolved.add(near.group(0)!);

    // Essential needs from the profile are never dropped by the parser.
    for (final n in profile.where((n) => n.level == NeedLevel.essential)) {
      essential
          .removeWhere((e) => e.featureId == n.featureId && n.minValue != null);
      add(essential, n.featureId, min: n.minValue);
    }
    for (final n in profile.where((n) => n.level == NeedLevel.preferred)) {
      if (essential.every((e) => e.featureId != n.featureId))
        add(preferred, n.featureId);
    }

    return SearchDraft(
      category: category,
      areaId: areaId,
      essential: essential,
      preferred: preferred,
      unresolved: unresolved,
    );
  }

  // ---------------------------------------------------------------- findMatches

  @override
  Future<List<VenueMatch>> findMatches(SearchDraft filters) async {
    await _load();
    await _wait();
    final now = _clock();
    final results = <VenueMatch>[];

    for (final v in _venues!) {
      if (filters.category != null && v.type != filters.category) continue;
      if (filters.areaId != null && v.areaId != filters.areaId) continue;

      final reasons = <MatchReason>[];
      for (final need in filters.essential) {
        reasons.add(_evaluate(v, need, now, essential: true));
      }
      var preferredSatisfied = 0;
      for (final need in filters.preferred) {
        final r = _evaluate(v, need, now, essential: false);
        if (r.outcome == ReasonOutcome.pass) preferredSatisfied++;
        reasons.add(r);
      }

      final ess = reasons.where((r) => r.essential);
      final state = ess.any((r) => r.outcome == ReasonOutcome.fail)
          ? MatchState.incompatible
          : ess.any((r) => r.outcome == ReasonOutcome.unknown)
              ? MatchState.needsConfirmation
              : MatchState.matches;

      results.add(VenueMatch(
          venue: v,
          state: state,
          reasons: reasons,
          preferredSatisfied: preferredSatisfied));
    }

    results.sort((a, b) {
      final s = a.state.index.compareTo(b.state.index);
      if (s != 0) return s;
      final p = b.preferredSatisfied.compareTo(a.preferredSatisfied);
      if (p != 0) return p;
      return b.venue.rating.mean.compareTo(a.venue.rating.mean);
    });
    return results;
  }

  MatchReason _evaluate(Venue v, Need need, DateTime now,
      {required bool essential}) {
    final f = v.feature(need.featureId);
    final state = f.effectiveState(now);
    ReasonOutcome outcome;

    if (need.featureId == 'quiet_hours') {
      // Preference only: a dated report counts, unknown stays visible.
      outcome = f.value == 'quiet' && state == EvidenceState.userReported
          ? ReasonOutcome.pass
          : f.value == 'busy'
              ? ReasonOutcome.fail
              : ReasonOutcome.unknown;
    } else if (state == EvidenceState.verifiedUnavailable) {
      outcome = ReasonOutcome.fail;
    } else if (state == EvidenceState.verifiedAvailable) {
      if (need.minValue != null) {
        final value = f.value is num ? f.value as num : null;
        outcome = value == null
            ? ReasonOutcome.unknown
            : value >= need.minValue!
                ? ReasonOutcome.pass
                : ReasonOutcome.fail;
      } else {
        outcome = ReasonOutcome.pass;
      }
    } else {
      // unknown, AI-observed, reported, stale, conflicting, not applicable:
      // never satisfies an essential requirement.
      outcome = ReasonOutcome.unknown;
    }

    return MatchReason(
      featureId: need.featureId,
      outcome: outcome,
      essential: essential,
      state: state,
      value: f.value,
      unit: f.unit,
      required: need.minValue,
    );
  }

  // ---------------------------------------------------------------- submissions

  int _seq = 0;

  @override
  Future<SubmissionReceipt> submitReview({
    required String venueId,
    required int rating,
    required String text,
    required DateTime visitDate,
    EvidencePhoto? photo,
  }) async {
    await _wait();
    if (rating < 1 || rating > 5) {
      throw const ApiError(
          code: 'invalid_rating',
          message: 'Rating must be 1 to 5',
          retryable: false);
    }
    if (photo != null && !photo.consent) {
      throw const ApiError(
          code: 'consent_required',
          message: 'Photo consent missing',
          retryable: false);
    }
    return SubmissionReceipt(
        id: 'rev_${++_seq}', status: 'pending', submittedAt: _clock());
  }

  @override
  Future<SubmissionReceipt> requestInformation(
      {required String venueId, required String featureId}) async {
    await _wait();
    return SubmissionReceipt(
        id: 'req_${++_seq}', status: 'pending', submittedAt: _clock());
  }
}
