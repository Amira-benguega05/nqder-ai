import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'firebase_config.dart';
import 'fixture_repository.dart';
import 'repository.dart';

/// Talks to the M2 backend (functions/src/index.ts, region europe-west1, and
/// the public Firestore documents).
///
/// Server: parseSearch, findMatches, venues and reviews (Firestore),
/// inspectContribution (photo uploaded first to media/{uid}/{mediaId}),
/// withdrawObservations, submitMeasurement, getImprovementPlan,
/// listPendingEvidence, moderateObservation, the owner's venues (users/{uid}).
/// submitReview, moderateReview, issueRecognition, revokeRecognition, and the
/// badge from venue.recognition (hidden once expired).
/// Still local until a callable exists: requestInformation.
/// The registry (features, areas, categories) ships with the app.
class RemoteRepository extends FixtureRepository {
  RemoteRepository(
      {FirebaseFunctions? functions,
      FirebaseStorage? storage,
      FirebaseAuth? auth,
      FirebaseFirestore? firestore,
      bool? remoteMatching})
      : _fn = functions ??
            FirebaseFunctions.instanceFor(region: FirebaseConfig.region),
        _storage = storage ?? FirebaseStorage.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance,
        remoteMatching = remoteMatching ??
            const bool.fromEnvironment('REMOTE_MATCHING', defaultValue: true);

  final FirebaseFunctions _fn;
  final FirebaseStorage _storage;
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  /// Matching on the server (default). REMOTE_MATCHING=false keeps it local.
  final bool remoteMatching;
  final _random = Random.secure();

  Future<Map<String, dynamic>> _call(
      String name, Map<String, dynamic> data) async {
    try {
      final res = await _fn
          .httpsCallable(name,
              options:
                  HttpsCallableOptions(timeout: const Duration(seconds: 45)))
          .call(data);
      return deep(res.data) as Map<String, dynamic>;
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
  @override
  Future<InspectionResult> inspectContribution({
    required String venueId,
    required String section,
    EvidencePhoto? photo,
    String? reviewText,
  }) async {
    final text = reviewText?.trim() ?? '';
    if (photo == null && text.isEmpty) {
      throw const ApiError(
          code: 'INVALID_ARGUMENT',
          message: 'Add a photo or a review',
          retryable: false);
    }
    String? mediaId;
    if (photo != null) mediaId = await _upload(photo);
    final res = await _call('inspectContribution', {
      'venueId': venueId,
      'section': section,
      if (text.isNotEmpty) 'reviewText': text,
      if (mediaId != null) 'mediaId': mediaId,
      'idempotencyKey': _key(),
    });
    return inspectionFromJson(res);
  }

  String _key() =>
      '${DateTime.now().millisecondsSinceEpoch}-${_random.nextInt(0x7fffffff).toRadixString(36)}';

  SubmissionReceipt _receipt(String id) =>
      SubmissionReceipt(id: id, status: 'pending', submittedAt: DateTime.now());

  // ------------------------------------------------------------ venues

  @override
  Future<Venue> venue(String venueId) async {
    final doc = await _db.doc('venues/$venueId').get();
    if (!doc.exists) {
      throw ApiError(
          code: 'NOT_FOUND',
          message: 'Unknown venue $venueId',
          retryable: false);
    }
    final reviews = await _db
        .collection('reviews')
        .where('venueId', isEqualTo: venueId)
        .where('moderationState', isEqualTo: 'published')
        .get();
    return venueFromDoc(
        doc.id, doc.data()!, [for (final r in reviews.docs) r.data()]);
  }

  /// Firestore venue doc (publicSummary) to the app model.
  static Venue venueFromDoc(
      String id, Map<String, dynamic> raw, List<Map<String, dynamic>> reviews) {
    final d = deep(raw) as Map<String, dynamic>;
    final summary = (d['publicSummary'] as Map<String, dynamic>?) ?? const {};
    return Venue.fromJson({
      'id': id,
      'name': d['name'] ?? id,
      'type': d['type'] ?? '',
      'areaId': d['areaId'] ?? '',
      'address': d['address'],
      'contact': d['contact'],
      'fictional': d['isSynthetic'] == true || d['fictional'] == true,
      'rating': summary['rating'],
      'features': summary['features'] ?? const [],
      'reviews': [for (final r in reviews) deep(r)],
    });
  }

  @override
  Future<List<Venue>> ownedVenues(String ownerId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const [];
    final user = await _db.doc('users/$uid').get();
    final owns = (user.data()?['owns'] as List? ?? const []).cast<String>();
    return [for (final v in owns) await venue(v)];
  }

  /// venue.recognition, issued by a moderator; hidden once expired.
  @override
  Future<Recognition?> recognition(String venueId) async {
    final doc = await _db.doc('venues/$venueId').get();
    final r = doc.data()?['recognition'];
    if (r is! Map) return null;
    final expires = DateTime.tryParse('${r['expiresAt']}');
    if (expires == null || !expires.isAfter(DateTime.now())) return null;
    final scope = (r['scope'] as List? ?? const []).cast<String>();
    final v = await venue(venueId);
    return Recognition(
      id: r['id'] as String?,
      criteria: [
        for (final f in v.features)
          if (scope.contains(f.featureId)) f
      ],
      verifiedAt: DateTime.tryParse('${r['issuedAt']}') ?? DateTime.now(),
      expiresAt: expires,
    );
  }

  @override
  Future<Recognition> issueRecognition({
    required String moderatorId,
    required String venueId,
    required List<String> scope,
    required String reason,
  }) async {
    await _call('issueRecognition',
        {'venueId': venueId, 'scope': scope, 'reason': reason});
    return (await recognition(venueId))!;
  }

  @override
  Future<void> revokeRecognition({
    required String moderatorId,
    required String recognitionId,
    required String reason,
  }) async {
    await _call('revokeRecognition',
        {'recognitionId': recognitionId, 'reason': reason});
  }

  // ------------------------------------------------------------ reviews

  @override
  Future<SubmissionReceipt> submitReview({
    required String venueId,
    required int rating,
    required String text,
    required DateTime visitDate,
    EvidencePhoto? photo,
  }) async {
    final mediaId = photo == null ? null : await _upload(photo);
    final res = await _call('submitReview', {
      'venueId': venueId,
      'rating': rating,
      'text': text,
      'visitDate': visitDate.toIso8601String(),
      if (mediaId != null) 'mediaId': mediaId,
      if (mediaId != null) 'photoConsent': photo!.consent,
      'idempotencyKey': _key(),
    });
    return _receipt(res['reviewId'] as String? ?? '');
  }

  @override
  Future<AuditEvent> moderateReview({
    required String moderatorId,
    required String reviewId,
    required bool publish,
    required String reason,
  }) async {
    await _call('moderateReview', {
      'reviewId': reviewId,
      'decision': publish ? 'publish' : 'reject',
      'reason': reason,
    });
    return AuditEvent(
      actorId: _auth.currentUser?.uid ?? moderatorId,
      action: publish ? 'review.publish' : 'review.reject',
      targetId: reviewId,
      timestamp: DateTime.now(),
      reason: reason,
    );
  }

  // ------------------------------------------------------------ owner evidence

  @override
  Future<SubmissionReceipt> submitObservations({
    required String ownerId,
    required String venueId,
    required List<Observation> observations,
    List<Observation> discarded = const [],
  }) async {
    // Findings are already pending on the server; drop the ones marked wrong.
    final ids = [
      for (final o in discarded)
        if (o.id != null) o.id!
    ];
    if (ids.isNotEmpty) {
      await _call('withdrawObservations', {
        'observationIds': ids,
        'reason': 'Marked incorrect by the submitter',
      });
    }
    return _receipt(observations.isEmpty ? '' : (observations.first.id ?? ''));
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
    final defs = await features();
    final def = defs.where((f) => f.id == featureId);
    final regUnit = def.isEmpty ? unit : (def.first.unit ?? unit);
    final mediaId = photo == null ? null : await _upload(photo);
    final res = await _call('submitMeasurement', {
      'venueId': venueId,
      'featureId': featureId,
      'value': value,
      'unit': regUnit,
      'measuredAt': measuredOn.toIso8601String(),
      'method': regUnit == 'steps' ? 'count' : 'tape_measure',
      if (requestId != null) 'requestId': requestId,
      if (mediaId != null) 'mediaId': mediaId,
      if (note != null && note.isNotEmpty) 'note': note,
      'idempotencyKey': _key(),
    });
    return _receipt(res['observationId'] as String? ?? '');
  }

  @override
  Future<List<ChecklistItem>> checklist(String venueId) async {
    final res = await _call('getImprovementPlan', {'venueId': venueId});
    final v = await venue(venueId);
    final now = DateTime.now();
    final planned = <String>{};
    final items = <ChecklistItem>[
      for (final i in (res['items'] as List).cast<Map<String, dynamic>>())
        () {
          planned.add(i['feature_id'] as String);
          final g = i['guideline_ref'] as Map<String, dynamic>?;
          return ChecklistItem(
            id: i['id'] as String,
            featureId: i['feature_id'] as String,
            priority: switch (i['priority']) {
              'critical_barrier' => ChecklistPriority.criticalBarrier,
              'critical_gap' => ChecklistPriority.criticalGap,
              'evidence_gap' => ChecklistPriority.evidenceGap,
              _ => ChecklistPriority.preferred,
            },
            status: switch (i['status']) {
              'resubmitted' => ChecklistStatus.resubmitted,
              'reviewed' => ChecklistStatus.reviewed,
              'resolved' => ChecklistStatus.resolved,
              _ => ChecklistStatus.open,
            },
            issue: _loc(i['issue_text']),
            action: _loc(i['action']),
            evidence: _loc(i['evidence_text']),
            guidelineId: g?['id'] as String?,
            reference: g == null
                ? null
                : [g['source'], g['section']].whereType<String>().join(' '),
          );
        }(),
    ];
    // Verified features the plan no longer lists: shown as done.
    for (final f in v.features) {
      final s = f.effectiveState(now);
      if (!planned.contains(f.featureId) &&
          f.featureId != 'quiet_hours' &&
          (s == EvidenceState.verifiedAvailable ||
              s == EvidenceState.verifiedUnavailable)) {
        items.add(ChecklistItem(
          id: '$venueId:${f.featureId}',
          featureId: f.featureId,
          priority: ChecklistPriority.preferred,
          status: ChecklistStatus.resolved,
          issue: const {},
          action: const {},
          evidence: const {},
        ));
      }
    }
    return items;
  }

  static Localized _loc(Object? v) => v is Map
      ? {for (final e in v.entries) e.key.toString(): e.value.toString()}
      : const {};

  // ------------------------------------------------------------ moderation

  @override
  Future<List<PendingEvidence>> pendingEvidence(String moderatorId) async {
    final res = await _call('listPendingEvidence', {'limit': 100});
    return [
      for (final i in (res['items'] as List).cast<Map<String, dynamic>>())
        PendingEvidence(
          id: i['id'] as String,
          venueId: i['venueId'] as String,
          venueName: (i['venueName'] as String?) ?? (i['venueId'] as String),
          featureId: i['featureId'] as String,
          kind:
              i['sourceType'] == 'measurement' ? 'measurement' : 'observation',
          submittedBy: i['submittedBy'] as String,
          submitterRole: (i['submitterRole'] as String?) ?? 'citizen',
          submittedAt: DateTime.tryParse(i['createdAt'] as String? ?? '') ??
              DateTime.now(),
          value: i['value'] is num ? i['value'] as num : null,
          unit: i['unit'] as String?,
          measuredOn: i['sourceType'] == 'measurement'
              ? DateTime.tryParse(i['capturedAt'] as String? ?? '')
              : null,
          note: i['note'] as String?,
          observation: i['observation'] as String?,
          hasPhoto: i['photoPath'] != null,
          photoPath: i['photoPath'] as String?,
          polarity: i['polarity'] as String?,
          quote: i['quote'] as String?,
        ),
      for (final r
          in (res['reviews'] as List? ?? const []).cast<Map<String, dynamic>>())
        PendingEvidence(
          id: r['id'] as String,
          venueId: r['venueId'] as String,
          venueName: (r['venueName'] as String?) ?? (r['venueId'] as String),
          featureId: '',
          kind: 'review',
          submittedBy: (r['authorUid'] as String?) ?? '',
          submitterRole: (r['authorRole'] as String?) ?? 'citizen',
          submittedAt: DateTime.tryParse(r['createdAt'] as String? ?? '') ??
              DateTime.now(),
          measuredOn: DateTime.tryParse(r['visitDate'] as String? ?? ''),
          rating: (r['rating'] as num?)?.toInt(),
          text: r['text'] as String?,
          hasPhoto: r['photoPath'] != null,
          photoPath: r['photoPath'] as String?,
        ),
    ];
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
    final res = await _call('moderateObservation', {
      'observationId': evidenceId,
      'decision': decision == ModerationDecision.approve ? 'approve' : 'reject',
      'reason': reason,
      if (value != null) 'value': value,
      if (value == null && present != null) 'value': present,
    });
    final f = res['feature'] as Map<String, dynamic>?;
    return AuditEvent(
      actorId: _auth.currentUser?.uid ?? moderatorId,
      action: 'observation.${decision.name}',
      targetId: evidenceId,
      timestamp: DateTime.now(),
      reason: reason,
      newState: f == null ? null : EvidenceState.parse(f['state'] as String?),
    );
  }

  /// Raw photo bytes for the moderator (storage.rules let moderators read media/**).
  Future<List<int>?> photoBytes(String path) =>
      _storage.ref(path).getData(6 * 1024 * 1024);

  /// media/{uid}/{mediaId}: the only place storage.rules lets the app write.
  Future<String> _upload(EvidencePhoto photo) async {
    final user = _auth.currentUser ?? (await _auth.signInAnonymously()).user!;
    final (ext, type) = _imageType(photo.fileName);
    final id =
        '${DateTime.now().millisecondsSinceEpoch}_${_random.nextInt(0x7fffffff).toRadixString(36)}.$ext';
    try {
      await _storage
          .ref('media/${user.uid}/$id')
          .putData(photo.bytes, SettableMetadata(contentType: type));
    } on FirebaseException catch (e) {
      throw ApiError(
          code: 'UPLOAD_FAILED', message: e.message ?? e.code, retryable: true);
    }
    return id;
  }

  static (String, String) _imageType(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    return switch (ext) {
      'png' => ('png', 'image/png'),
      'webp' => ('webp', 'image/webp'),
      'heic' || 'heif' => ('heic', 'image/heic'),
      _ => ('jpg', 'image/jpeg'),
    };
  }

  /// InspectResponse (contracts/schemas/ai.schema.json) to the app model.
  static InspectionResult inspectionFromJson(Map<String, dynamic> raw) {
    final r = deep(raw) as Map<String, dynamic>;
    final meta = (r['meta'] as Map<String, dynamic>?) ?? const {};
    final mode = (meta['mode'] as String?) ?? 'live';
    return InspectionResult(
      observations: [
        for (final o
            in (r['observations'] as List).cast<Map<String, dynamic>>())
          Observation(
            id: o['id'] as String?,
            featureId: o['feature_id'] as String,
            observation: o['observation'] as String,
            source: o['source'] == 'photo' ? 'photo' : 'review',
            quote: o['quote'] as String?,
            value: o['value'] as num?,
            unit: o['unit'] as String?,
            polarity: (o['polarity'] as String?) ?? 'uncertain',
            cue: o['visible_cue'] as String?,
          ),
      ],
      requests: [
        for (final q in (r['requests'] as List).cast<Map<String, dynamic>>())
          EvidenceRequest(
            id: q['id'] as String?,
            featureId: q['feature_id'] as String,
            // The app's follow-up form takes a measured value or a photo.
            kind: q['kind'] == 'measurement' || q['kind'] == 'count'
                ? 'measurement'
                : 'photo',
            unit: (q['unit'] as String?) ??
                (q['kind'] == 'count' ? 'steps' : null),
            instruction: Map<String, String>.from(
                (q['instruction'] as Map?) ?? const {}),
          ),
      ],
      modelVersion: [meta['provider'], meta['model'], meta['promptVersion']]
          .whereType<String>()
          .join(' / '),
      recorded: mode != 'live',
      mode: mode,
      recordedAt: DateTime.tryParse((meta['recordedAt'] as String?) ?? ''),
      unsupported: (r['unsupported'] as List? ?? const []).cast<String>(),
    );
  }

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
