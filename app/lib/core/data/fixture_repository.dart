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
  List<Map<String, dynamic>>? _guidelines;
  final List<_Pending> _pending = [];
  final List<AuditEvent> audit = [];
  static const _owners = {'ven_cafe_atlas': DemoAccounts.owner};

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
    final g = jsonDecode(
        await rootBundle.loadString('assets/fixtures/guidelines.json'));
    _guidelines = List<Map<String, dynamic>>.from(g['snippets'] as List);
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
    await _load();
    final id = 'rev_${++_seq}';
    _pendingReviews.add(PendingEvidence(
      id: id,
      venueId: venueId,
      venueName: _venue(venueId).name,
      featureId: '',
      kind: 'review',
      submittedBy: 'guest',
      submitterRole: 'citizen',
      submittedAt: _clock(),
      rating: rating,
      text: text,
      measuredOn: visitDate,
      hasPhoto: photo != null,
    ));
    return SubmissionReceipt(id: id, status: 'pending', submittedAt: _clock());
  }

  final List<PendingEvidence> _pendingReviews = [];
  final Map<String, Recognition> _recognitions = {};

  @override
  Future<SubmissionReceipt> requestInformation(
      {required String venueId, required String featureId}) async {
    await _wait();
    return SubmissionReceipt(
        id: 'req_${++_seq}', status: 'pending', submittedAt: _clock());
  }

  // ================================================================ owner side

  Venue _venue(String id) => _venues!.firstWhere(
        (v) => v.id == id,
        orElse: () => throw const ApiError(
            code: 'not_found', message: 'Venue not found', retryable: false),
      );

  void _replace(Venue v) {
    final i = _venues!.indexWhere((x) => x.id == v.id);
    _venues![i] = v;
  }

  @override
  Future<List<Venue>> ownedVenues(String ownerId) async {
    await _load();
    await _wait();
    return [
      for (final v in _venues!)
        if (_owners[v.id] == ownerId) v
    ];
  }

  // Words that point to a feature in a review (Darja Latin, French, Arabic, English).
  static const _kwRamp = ['ramp', 'rampe', 'منحدر'];
  static const _kwNarrow = [
    'dayeq',
    'dayqa',
    'étroit',
    'etroit',
    'narrow',
    'ضيق',
    'ضيقة'
  ];
  static const _kwSteps = [
    'drouj',
    'darjat',
    'daraj',
    'marche',
    'escalier',
    'step',
    'درج'
  ];
  static const _kwWc = ['twalet', 'toilet', 'wc', 'mirhad', 'مرحاض'];

  /// The clause (between punctuation) that contains the keyword, quoted
  /// as written so the owner sees exactly what the AI relied on.
  String? _quote(String text, List<String> words) {
    final clauses = text.split(RegExp(
        r'[,.;!?،؛\n]+|\b(?:bessah|mais|but|walakin)\b',
        caseSensitive: false));
    for (final w in words) {
      for (final c in clauses) {
        if (c.toLowerCase().contains(w)) {
          final q = c.trim();
          return q.length > 80 ? '${q.substring(0, 77)}...' : q;
        }
      }
    }
    return null;
  }

  Map<String, dynamic>? _snippet(String featureId, {String? priority}) {
    for (final g in _guidelines!) {
      if (g['feature_id'] == featureId &&
          (priority == null || g['priority'] == priority)) return g;
    }
    return priority == null ? null : _snippet(featureId);
  }

  Localized _action(String featureId) {
    final g = _snippet(featureId, priority: 'critical');
    return g == null ? const {} : Map<String, String>.from(g['action'] as Map);
  }

  @override
  Future<InspectionResult> inspectContribution({
    required String venueId,
    required String section,
    EvidencePhoto? photo,
    String? reviewText,
  }) async {
    await _load();
    await Future.delayed(latency * 3);
    final text = (reviewText ?? '').trim();
    if (photo == null && text.isEmpty) {
      throw const ApiError(
          code: 'empty_contribution',
          message: 'Add a photo or a review',
          retryable: false);
    }
    if (photo != null && !photo.consent) {
      throw const ApiError(
          code: 'consent_required',
          message: 'Photo consent missing',
          retryable: false);
    }
    const noDims = {
      'fr':
          'Une photo ordinaire ne permet pas de connaître une pente ni une largeur.',
      'ar': 'لا تسمح صورة عادية بمعرفة الانحدار أو العرض.',
      'en': 'An ordinary photo cannot establish a gradient or a width.',
    };
    final obs = <Observation>[];
    if (photo != null && section == 'entrance') {
      obs.add(const Observation(
          featureId: 'stairs',
          observation: 'visible_steps',
          source: 'photo',
          uncertainty: {
            'fr':
                'Le nombre exact de marches et le trajet complet ne sont pas visibles.',
            'ar': 'العدد الدقيق للدرجات والمسار الكامل غير ظاهرين.',
            'en':
                'The exact number of steps and the full route are not visible.',
          }));
      obs.add(const Observation(
          featureId: 'ramp',
          observation: 'ramp_candidate',
          source: 'photo',
          uncertainty: noDims));
    }
    if (text.isNotEmpty) {
      final q1 = _quote(text, _kwRamp);
      if (q1 != null &&
          obs.every((o) => o.featureId != 'ramp' || o.source != 'review')) {
        obs.add(Observation(
            featureId: 'ramp',
            observation: 'reported_present',
            source: 'review',
            quote: q1));
      }
      final q2 = _quote(text, _kwNarrow);
      if (q2 != null) {
        obs.add(Observation(
            featureId: 'door_clearance',
            observation: 'reported_narrow',
            source: 'review',
            quote: q2,
            unit: 'cm',
            uncertainty: noDims));
      }
      final q3 = _quote(text, _kwSteps);
      if (q3 != null && photo == null) {
        obs.add(Observation(
            featureId: 'stairs',
            observation: 'reported_present',
            source: 'review',
            quote: q3));
      }
      final q4 = _quote(text, _kwWc);
      if (q4 != null) {
        obs.add(Observation(
            featureId: 'accessible_wc',
            observation: 'reported_present',
            source: 'review',
            quote: q4));
      }
    }

    final reqs = <EvidenceRequest>[];
    final ids = obs.map((o) => o.featureId).toSet();
    if (section == 'entrance') {
      reqs.add(const EvidenceRequest(
          featureId: 'step_free_entrance',
          kind: 'photo',
          instruction: {
            'fr':
                'Ajoutez une vue complète de l’entrée et de l’accès depuis le trottoir.',
            'ar': 'أضف صورة كاملة للمدخل والطريق من الرصيف.',
            'en':
                'Upload a full view of the entrance and the approach from the pavement.',
          }));
    }
    if (ids.contains('door_clearance') || section == 'entrance') {
      reqs.add(EvidenceRequest(
          featureId: 'door_clearance',
          kind: 'measurement',
          unit: 'cm',
          instruction: _action('door_clearance')));
    }
    if (ids.contains('ramp')) {
      reqs.add(EvidenceRequest(
          featureId: 'ramp',
          kind: 'measurement',
          unit: 'cm',
          instruction: _action('ramp')));
    }
    if (ids.contains('accessible_wc') || section == 'wc') {
      reqs.add(EvidenceRequest(
          featureId: 'accessible_wc',
          kind: 'measurement',
          unit: 'cm',
          instruction: _action('accessible_wc')));
    }
    return InspectionResult(
        observations: obs,
        requests: reqs,
        modelVersion: 'fixture-v1',
        recorded: true);
  }

  @override
  Future<SubmissionReceipt> submitObservations({
    required String ownerId,
    required String venueId,
    required List<Observation> observations,
    List<Observation> discarded = const [],
  }) async {
    await _load();
    await _wait();
    if (_owners[venueId] != ownerId) {
      throw const ApiError(
          code: 'forbidden',
          message: 'Not the owner of this venue',
          retryable: false);
    }
    var v = _venue(venueId);
    for (final o in observations) {
      final f = v.feature(o.featureId);
      if (f.state != EvidenceState.unknown)
        continue; // never overwrite stronger evidence
      v = v.withFeature(VenueFeature(
        featureId: o.featureId,
        state: o.source == 'photo'
            ? EvidenceState.aiObserved
            : EvidenceState.userReported,
        unit: o.unit,
        sourceType: o.source == 'photo' ? 'ai' : 'owner',
        capturedAt: _clock(),
      ));
      _pending.add(_Pending(
        PendingEvidence(
          id: 'ev_${++_seq}',
          venueId: venueId,
          venueName: v.name,
          featureId: o.featureId,
          kind: 'observation',
          observation: o.observation,
          note: o.quote,
          submittedBy: ownerId,
          submitterRole: 'owner',
          submittedAt: _clock(),
          hasPhoto: o.source == 'photo',
        ),
        f,
      ));
    }
    _replace(v);
    return SubmissionReceipt(
        id: 'obs_${++_seq}', status: 'pending', submittedAt: _clock());
  }

  @override
  Future<SubmissionReceipt> submitMeasurement({
    required String ownerId,
    required String venueId,
    required String featureId,
    required num value,
    required String unit,
    required DateTime measuredOn,
    String? note,
    EvidencePhoto? photo,
    String? requestId,
  }) async {
    await _load();
    await _wait();
    if (_owners[venueId] != ownerId) {
      throw const ApiError(
          code: 'forbidden',
          message: 'Not the owner of this venue',
          retryable: false);
    }
    if (value <= 0 || value > 1000) {
      throw const ApiError(
          code: 'invalid_value',
          message: 'Value out of range',
          retryable: false);
    }
    var v = _venue(venueId);
    final prior = v.feature(featureId);
    if (!prior.state.isVerified) {
      v = v.withFeature(VenueFeature(
        featureId: featureId,
        state: EvidenceState.userReported,
        value: value,
        unit: unit,
        sourceType: 'owner',
        method: 'tape_measure',
        capturedAt: measuredOn,
      ));
      _replace(v);
    }
    final id = 'ev_${++_seq}';
    _pending.add(_Pending(
      PendingEvidence(
        id: id,
        venueId: venueId,
        venueName: v.name,
        featureId: featureId,
        kind: 'measurement',
        value: value,
        unit: unit,
        measuredOn: measuredOn,
        note: note,
        submittedBy: ownerId,
        submitterRole: 'owner',
        submittedAt: _clock(),
        hasPhoto: photo != null,
      ),
      prior,
    ));
    return SubmissionReceipt(id: id, status: 'pending', submittedAt: _clock());
  }

  @override
  Future<List<PendingEvidence>> pendingEvidence(String moderatorId) async {
    await _load();
    await _wait();
    if (moderatorId != DemoAccounts.moderator) {
      throw const ApiError(
          code: 'forbidden',
          message: 'Moderator role required',
          retryable: false);
    }
    // Measurements first (they can change a match), then newest first.
    final list = [for (final p in _pending.reversed) p.evidence];
    final measurements = list.where((e) => e.kind == 'measurement');
    final others = list.where((e) => e.kind != 'measurement');
    return [...measurements, ...others, ..._pendingReviews];
  }

  @override
  Future<AuditEvent> moderate({
    required String moderatorId,
    required String evidenceId,
    required ModerationDecision decision,
    num? value,
    bool? present,
    required String reason,
  }) async {
    await _load();
    await _wait();
    if (moderatorId != DemoAccounts.moderator) {
      throw const ApiError(
          code: 'forbidden',
          message: 'Moderator role required',
          retryable: false);
    }
    final i = _pending.indexWhere((p) => p.evidence.id == evidenceId);
    if (i < 0)
      throw const ApiError(
          code: 'not_found', message: 'Evidence not found', retryable: false);
    final p = _pending[i];
    if (p.evidence.submittedBy == moderatorId) {
      throw const ApiError(
          code: 'self_review',
          message: 'You cannot review your own submission',
          retryable: false);
    }
    if (reason.trim().isEmpty) {
      throw const ApiError(
          code: 'reason_required',
          message: 'A reason is required',
          retryable: false);
    }
    var v = _venue(p.evidence.venueId);
    final before = v.feature(p.evidence.featureId).state;
    final now = _clock();
    VenueFeature after;
    if (decision == ModerationDecision.approve) {
      final val = value ?? p.evidence.value;
      after = VenueFeature(
        featureId: p.evidence.featureId,
        state: EvidenceState.verifiedAvailable,
        value: val ?? true,
        unit: p.evidence.unit,
        sourceType: 'moderator_review',
        method: p.evidence.kind == 'measurement' ? 'tape_measure' : 'visit',
        capturedAt: p.evidence.measuredOn ?? p.evidence.submittedAt,
        reviewedAt: now,
        validUntil: now.add(const Duration(days: 90)),
      );
    } else {
      after = p.prior;
    }
    v = v.withFeature(after);
    _replace(v);
    _pending.removeAt(i);
    final event = AuditEvent(
      actorId: moderatorId,
      action: decision == ModerationDecision.approve ? 'approve' : 'reject',
      targetId: evidenceId,
      timestamp: now,
      reason: reason.trim(),
      priorState: before,
      newState: after.state,
    );
    audit.add(event);
    return event;
  }

  // -------------------------------------------------------------- checklist

  static const _physical = [
    'step_free_entrance',
    'door_clearance',
    'stairs',
    'ramp',
    'accessible_wc',
    'interior_circulation',
    'accessible_seating',
    'accessible_parking',
  ];

  @override
  Future<List<ChecklistItem>> checklist(String venueId) async {
    await _load();
    await _wait();
    final v = _venue(venueId);
    final now = _clock();
    final pendingIds = {
      for (final p in _pending)
        if (p.evidence.venueId == venueId) p.evidence.featureId
    };
    final items = <ChecklistItem>[];
    for (final id in [..._physical, 'quiet_hours']) {
      final f = v.feature(id);
      final st = f.effectiveState(now);
      if (st == EvidenceState.notApplicable) continue;
      final g = _snippet(id, priority: 'critical') ?? _snippet(id);
      final critical = g?['priority'] == 'critical';
      ChecklistPriority prio;
      Localized issue;
      if (st == EvidenceState.verifiedUnavailable) {
        prio = ChecklistPriority.criticalBarrier;
        issue = const {
          'fr': 'Obstacle vérifié',
          'ar': 'عائق محقق',
          'en': 'Verified barrier'
        };
      } else if (st == EvidenceState.verifiedAvailable) {
        prio = critical
            ? ChecklistPriority.criticalGap
            : ChecklistPriority.preferred;
        issue = const {'fr': 'Vérifié', 'ar': 'محقق', 'en': 'Verified'};
      } else if (st == EvidenceState.conflicting || st == EvidenceState.stale) {
        prio = critical
            ? ChecklistPriority.criticalGap
            : ChecklistPriority.preferred;
        issue = const {
          'fr': 'À revérifier',
          'ar': 'يجب إعادة التحقق',
          'en': 'Needs recheck'
        };
      } else if (st == EvidenceState.unknown) {
        prio = id == 'quiet_hours' || !critical
            ? ChecklistPriority.preferred
            : ChecklistPriority.criticalGap;
        issue = const {
          'fr': 'Aucune preuve',
          'ar': 'لا يوجد دليل',
          'en': 'No evidence yet'
        };
      } else {
        prio = critical
            ? ChecklistPriority.criticalGap
            : ChecklistPriority.preferred;
        issue = const {
          'fr': 'Signalé, non vérifié',
          'ar': 'مُبلغ عنه، غير محقق',
          'en': 'Reported, not verified'
        };
      }
      final status = st == EvidenceState.verifiedAvailable
          ? ChecklistStatus.resolved
          : pendingIds.contains(id)
              ? ChecklistStatus.resubmitted
              : ChecklistStatus.open;
      final ref = g?['reference'] as Map?;
      final evidence = g?['evidence_request'] as Map?;
      items.add(ChecklistItem(
        id: 'imp_${v.id}_$id',
        featureId: id,
        priority: prio,
        status: status,
        issue: issue,
        action:
            g == null ? const {} : Map<String, String>.from(g['action'] as Map),
        evidence: _evidenceText(evidence),
        guidelineId: g?['id'] as String?,
        reference: ref == null
            ? null
            : '${ref['source']} ${ref['section'] ?? ''}'.trim(),
      ));
    }
    items.sort((a, b) {
      final r = (a.status == ChecklistStatus.resolved ? 1 : 0)
          .compareTo(b.status == ChecklistStatus.resolved ? 1 : 0);
      return r != 0 ? r : a.priority.index.compareTo(b.priority.index);
    });
    return items;
  }

  Localized _evidenceText(Map? e) {
    if (e == null) return const {};
    final unit = e['unit'];
    final kind = e['kind'] as String? ?? '';
    if (kind.contains('measurement') || kind == 'composite') {
      return {
        'fr': 'Mesure en ${unit ?? 'cm'}, date de la mesure, photo facultative',
        'ar':
            'قياس بـ${unit == 'cm' || unit == null ? 'السنتيمتر' : unit}، تاريخ القياس، صورة اختيارية',
        'en': 'Measurement in ${unit ?? 'cm'}, date measured, optional photo',
      };
    }
    if (kind == 'count') {
      return const {
        'fr': 'Nombre de marches et photo',
        'ar': 'عدد الدرجات وصورة',
        'en': 'Step count and a photo'
      };
    }
    return const {
      'fr': 'Note datée',
      'ar': 'ملاحظة مؤرخة',
      'en': 'A dated note'
    };
  }

  @override
  Future<Recognition?> recognition(String venueId) async {
    await _load();
    await _wait();
    final r = _recognitions[venueId];
    if (r == null || !r.activeAt(_clock())) return null;
    // Ends on its own if a check in scope stops being verified.
    final v = _venue(venueId);
    final now = _clock();
    final still = r.criteria.every((c) =>
        v.feature(c.featureId).effectiveState(now) ==
        EvidenceState.verifiedAvailable);
    return still ? r : null;
  }

  @override
  Future<Recognition> issueRecognition({
    required String moderatorId,
    required String venueId,
    required List<String> scope,
    required String reason,
  }) async {
    await _load();
    await _wait();
    if (moderatorId != DemoAccounts.moderator) {
      throw const ApiError(
          code: 'PERMISSION_DENIED',
          message: 'Moderator role required',
          retryable: false);
    }
    if (reason.trim().isEmpty) {
      throw const ApiError(
          code: 'INVALID_ARGUMENT',
          message: 'reason is required',
          retryable: false);
    }
    final v = _venue(venueId);
    final eligible = recognitionOf(v, _clock());
    final inScope = [
      for (final f in eligible?.criteria ?? const <VenueFeature>[])
        if (scope.contains(f.featureId)) f
    ];
    if (scope.isEmpty || inScope.length != scope.toSet().length) {
      throw const ApiError(
          code: 'CONFLICT',
          message: 'Every check in scope must be verified and fresh',
          retryable: false);
    }
    final r = Recognition(
      id: 'rec_${++_seq}',
      criteria: inScope,
      verifiedAt: _clock(),
      expiresAt: inScope
          .map((f) => f.validUntil!)
          .reduce((a, b) => a.isBefore(b) ? a : b),
    );
    _recognitions[venueId] = r;
    return r;
  }

  @override
  Future<void> revokeRecognition({
    required String moderatorId,
    required String recognitionId,
    required String reason,
  }) async {
    await _wait();
    if (reason.trim().isEmpty) {
      throw const ApiError(
          code: 'INVALID_ARGUMENT',
          message: 'reason is required',
          retryable: false);
    }
    _recognitions.removeWhere((_, r) => r.id == recognitionId);
  }

  @override
  Future<AuditEvent> moderateReview({
    required String moderatorId,
    required String reviewId,
    required bool publish,
    required String reason,
  }) async {
    await _load();
    await _wait();
    if (moderatorId != DemoAccounts.moderator) {
      throw const ApiError(
          code: 'PERMISSION_DENIED',
          message: 'Moderator role required',
          retryable: false);
    }
    if (reason.trim().isEmpty) {
      throw const ApiError(
          code: 'INVALID_ARGUMENT',
          message: 'reason is required',
          retryable: false);
    }
    final i = _pendingReviews.indexWhere((r) => r.id == reviewId);
    if (i < 0)
      throw const ApiError(
          code: 'NOT_FOUND', message: 'Unknown review', retryable: false);
    final p = _pendingReviews.removeAt(i);
    if (publish) {
      final v = _venue(p.venueId);
      final reviews = [
        Review(rating: p.rating!, text: p.text ?? '', visitDate: p.measuredOn),
        ...v.reviews
      ];
      final mean = reviews.isEmpty
          ? 0.0
          : ((v.rating.mean * v.rating.count + p.rating!) /
                      (v.rating.count + 1) *
                      10)
                  .round() /
              10;
      _replace(Venue(
        id: v.id,
        name: v.name,
        type: v.type,
        areaId: v.areaId,
        address: v.address,
        contact: v.contact,
        fictional: v.fictional,
        rating: RatingSummary(
            mean: mean,
            count: v.rating.count + 1,
            lastVisit: p.measuredOn ?? v.rating.lastVisit),
        features: v.features,
        reviews: reviews,
      ));
    }
    final event = AuditEvent(
      actorId: moderatorId,
      action: publish ? 'review.publish' : 'review.reject',
      targetId: reviewId,
      timestamp: _clock(),
      reason: reason.trim(),
    );
    audit.add(event);
    return event;
  }

  /// Scoped recognition: verified physical criteria with review and expiry
  /// dates; null when none. Shared with the remote repository.
  static Recognition? recognitionOf(Venue v, DateTime now) {
    final passed = [
      for (final f in v.features)
        if (_physical.contains(f.featureId) &&
            f.effectiveState(now) == EvidenceState.verifiedAvailable &&
            f.reviewedAt != null &&
            f.validUntil != null)
          f
    ];
    if (passed.isEmpty) return null;
    final verifiedAt =
        passed.map((f) => f.reviewedAt!).reduce((a, b) => a.isAfter(b) ? a : b);
    final expiresAt = passed
        .map((f) => f.validUntil!)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    return Recognition(
        criteria: passed, verifiedAt: verifiedAt, expiresAt: expiresAt);
  }
}

class _Pending {
  _Pending(this.evidence, this.prior);
  final PendingEvidence evidence;
  final VenueFeature prior;
}
