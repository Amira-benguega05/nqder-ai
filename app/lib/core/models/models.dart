// Shared DTOs for Nqder AI. Field names follow the V3 specification
// (data model, page 13). Keep them in sync with contracts/schemas.

typedef Localized = Map<String, String>;

String pickLang(Localized? m, String lang) {
  if (m == null || m.isEmpty) return '';
  return m[lang] ?? m['fr'] ?? m['en'] ?? m.values.first;
}

Localized _loc(dynamic v) =>
    v == null ? <String, String>{} : Map<String, String>.from(v as Map);

DateTime? _date(dynamic v) => v == null ? null : DateTime.parse(v as String);

/// Feature registry entry (contracts/features.json).
class FeatureDef {
  const FeatureDef({
    required this.id,
    required this.type,
    required this.labels,
    required this.hints,
    this.unit,
    this.priority = 9,
    this.preferenceOnly = false,
  });

  final String id;
  final String type; // boolean | numeric | composite | time_dependent
  final String? unit;
  final int priority;
  final bool preferenceOnly;
  final Localized labels;
  final Localized hints;

  bool get isNumeric => type == 'numeric';

  factory FeatureDef.fromJson(Map<String, dynamic> j) => FeatureDef(
        id: j['id'] as String,
        type: j['type'] as String,
        unit: j['unit'] as String?,
        priority: (j['priority'] as num?)?.toInt() ?? 9,
        preferenceOnly: j['preferenceOnly'] as bool? ?? false,
        labels: _loc(j['labels']),
        hints: _loc(j['hints']),
      );
}

class Area {
  const Area({required this.id, required this.labels, this.aliases = const []});
  final String id;
  final Localized labels;
  final List<String> aliases;

  factory Area.fromJson(Map<String, dynamic> j) => Area(
        id: j['id'] as String,
        labels: _loc(j['labels']),
        aliases: List<String>.from(j['aliases'] as List? ?? const []),
      );
}

typedef Category = Area;

/// How strongly the person needs a feature.
enum NeedLevel { none, preferred, essential }

/// One access need in a person's profile or a search.
class Need {
  const Need({required this.featureId, required this.level, this.minValue});
  final String featureId;
  final NeedLevel level;

  /// Optional numeric requirement, e.g. door clear width >= 90 cm.
  final num? minValue;

  Need copyWith({NeedLevel? level, num? minValue, bool clearMin = false}) =>
      Need(
        featureId: featureId,
        level: level ?? this.level,
        minValue: clearMin ? null : (minValue ?? this.minValue),
      );

  /// findMatches need: a number in the feature's unit, "quiet" for the
  /// preference-only quiet_hours (true would never match it), else true.
  Map<String, dynamic> toJson() => {
        'feature_id': featureId,
        'value': minValue ?? (featureId == 'quiet_hours' ? 'quiet' : true),
      };
}

/// Evidence states (V3 page 10). Status text is always shown with an icon,
/// never by colour alone.
enum EvidenceState {
  unknown,
  aiObserved,
  userReported,
  verifiedAvailable,
  verifiedUnavailable,
  conflicting,
  stale,
  notApplicable;

  static EvidenceState parse(String? s) => switch (s) {
        'ai_observed' => aiObserved,
        'user_reported' => userReported,
        'verified_available' => verifiedAvailable,
        'verified_unavailable' => verifiedUnavailable,
        'conflicting' => conflicting,
        'stale' => stale,
        'not_applicable' => notApplicable,
        _ => unknown,
      };

  bool get isVerified =>
      this == verifiedAvailable || this == verifiedUnavailable;
}

class VenueFeature {
  const VenueFeature({
    required this.featureId,
    required this.state,
    this.value,
    this.unit,
    this.sourceType,
    this.method,
    this.capturedAt,
    this.reviewedAt,
    this.validUntil,
    this.note = const {},
  });

  final String featureId;
  final EvidenceState state;
  final dynamic value;
  final String? unit;
  final String? sourceType; // moderator_visit | owner | citizen | ai
  final String? method; // visit | tape_measure | count
  final DateTime? capturedAt;
  final DateTime? reviewedAt;
  final DateTime? validUntil;
  final Localized note;

  factory VenueFeature.fromJson(Map<String, dynamic> j) => VenueFeature(
        featureId: j['featureId'] as String,
        state: EvidenceState.parse(j['state'] as String?),
        value: j['value'],
        unit: j['unit'] as String?,
        sourceType: j['sourceType'] as String?,
        method: j['method'] as String?,
        capturedAt: _date(j['capturedAt']),
        reviewedAt: _date(j['reviewedAt']),
        validUntil: _date(j['validUntil']),
        note: _loc(j['note']),
      );

  /// The state as shown to people: verified evidence past its expiry is
  /// displayed as stale. The backend owns this rule; this only mirrors it.
  EvidenceState effectiveState(DateTime now) {
    if (state.isVerified && validUntil != null && validUntil!.isBefore(now)) {
      return EvidenceState.stale;
    }
    return state;
  }
}

class Review {
  const Review({required this.rating, required this.text, this.visitDate});
  final int rating;
  final String text;
  final DateTime? visitDate;

  factory Review.fromJson(Map<String, dynamic> j) => Review(
        rating: (j['rating'] as num).toInt(),
        text: j['text'] as String? ?? '',
        visitDate: _date(j['visitDate']),
      );
}

class RatingSummary {
  const RatingSummary(
      {required this.mean, required this.count, this.lastVisit});
  final double mean;
  final int count;
  final DateTime? lastVisit;

  factory RatingSummary.fromJson(Map<String, dynamic>? j) => j == null
      ? const RatingSummary(mean: 0, count: 0)
      : RatingSummary(
          mean: (j['mean'] as num?)?.toDouble() ?? 0,
          count: (j['count'] as num).toInt(),
          lastVisit: _date(j['lastVisit']),
        );
}

class Venue {
  const Venue({
    required this.id,
    required this.name,
    required this.type,
    required this.areaId,
    required this.address,
    required this.features,
    required this.rating,
    this.contact,
    this.reviews = const [],
    this.fictional = false,
  });

  final String id;
  final String name;
  final String type;
  final String areaId;
  final String address;
  final String? contact;
  final bool fictional;
  final RatingSummary rating;
  final List<VenueFeature> features;
  final List<Review> reviews;

  VenueFeature feature(String id) => features.firstWhere(
        (f) => f.featureId == id,
        orElse: () => VenueFeature(featureId: id, state: EvidenceState.unknown),
      );

  factory Venue.fromJson(Map<String, dynamic> j) => Venue(
        id: j['id'] as String,
        name: j['name'] as String,
        type: j['type'] as String,
        areaId: j['areaId'] as String,
        address: j['address'] as String? ?? '',
        contact: j['contact'] as String?,
        fictional: j['fictional'] as bool? ?? false,
        rating: RatingSummary.fromJson(j['rating'] as Map<String, dynamic>?),
        features: [
          for (final f in (j['features'] as List? ?? const []))
            VenueFeature.fromJson(f as Map<String, dynamic>)
        ],
        reviews: [
          for (final r in (j['reviews'] as List? ?? const []))
            Review.fromJson(r as Map<String, dynamic>)
        ],
      );
}

/// Draft filters returned by parseSearch. The person confirms or edits them
/// before any search runs.
class SearchDraft {
  const SearchDraft({
    this.category,
    this.areaId,
    this.essential = const [],
    this.preferred = const [],
    this.unresolved = const [],
  });

  final String? category;
  final String? areaId;
  final List<Need> essential;
  final List<Need> preferred;
  final List<String> unresolved;

  SearchDraft copyWith({
    String? category,
    bool clearCategory = false,
    String? areaId,
    bool clearArea = false,
    List<Need>? essential,
    List<Need>? preferred,
    List<String>? unresolved,
  }) =>
      SearchDraft(
        category: clearCategory ? null : (category ?? this.category),
        areaId: clearArea ? null : (areaId ?? this.areaId),
        essential: essential ?? this.essential,
        preferred: preferred ?? this.preferred,
        unresolved: unresolved ?? this.unresolved,
      );
}

enum MatchState { matches, needsConfirmation, incompatible }

enum ReasonOutcome { pass, fail, unknown }

class MatchReason {
  const MatchReason({
    required this.featureId,
    required this.outcome,
    required this.essential,
    required this.state,
    this.value,
    this.unit,
    this.required,
  });

  final String featureId;
  final ReasonOutcome outcome;
  final bool essential;
  final EvidenceState state;
  final dynamic value;
  final String? unit;
  final num? required;
}

class VenueMatch {
  const VenueMatch({
    required this.venue,
    required this.state,
    required this.reasons,
    required this.preferredSatisfied,
  });

  final Venue venue;
  final MatchState state;
  final List<MatchReason> reasons;
  final int preferredSatisfied;
}

/// Result of submitReview: the review is never published directly.
class SubmissionReceipt {
  const SubmissionReceipt(
      {required this.id, required this.status, required this.submittedAt});
  final String id;
  final String status; // pending
  final DateTime submittedAt;
}

/// Error envelope shared with the backend: code, message, retryable.
class ApiError implements Exception {
  const ApiError(
      {required this.code, required this.message, this.retryable = true});
  final String code;
  final String message;
  final bool retryable;

  @override
  String toString() => 'ApiError($code): $message';
}

// ------------------------------------------------------------------ owner side

extension VenueCopy on Venue {
  Venue withFeature(VenueFeature f) => Venue(
        id: id,
        name: name,
        type: type,
        areaId: areaId,
        address: address,
        contact: contact,
        fictional: fictional,
        rating: rating,
        reviews: reviews,
        features: [
          for (final x in features)
            if (x.featureId == f.featureId) f else x,
          if (features.every((x) => x.featureId != f.featureId)) f,
        ],
      );
}

/// One observation from inspectContribution (spec page 9). The model never
/// sets a verified state: these are candidates only.
class Observation {
  const Observation({
    this.id,
    required this.featureId,
    required this.observation,
    required this.source,
    this.quote,
    this.value,
    this.unit,
    this.uncertainty = const {},
    this.polarity = 'uncertain',
    this.cue,
  });

  /// Server id once saved as pending evidence (null in demo mode).
  final String? id;
  final String featureId;

  /// e.g. ramp_candidate, visible_steps, reported_narrow, reported_present.
  final String observation;
  final String source; // photo | review
  final String? quote;
  final num? value; // null when the photo or text cannot establish it
  final String? unit;
  final Localized uncertainty;

  /// positive | negative | uncertain (from the AI service).
  final String polarity;

  /// What is visible on the photo, in the AI's words (source = photo).
  final String? cue;

  Observation copyWith({String? observation}) => Observation(
        id: id,
        featureId: featureId,
        observation: observation ?? this.observation,
        source: source,
        quote: quote,
        value: value,
        unit: unit,
        uncertainty: uncertainty,
        polarity: polarity,
        cue: cue,
      );
}

/// A follow-up the AI asks for: a measurement or a specific photo.
class EvidenceRequest {
  const EvidenceRequest({
    this.id,
    required this.featureId,
    required this.kind,
    required this.instruction,
    this.unit,
  });

  /// Server request id, sent back with the answer (requestId).
  final String? id;
  final String featureId;
  final String kind; // measurement | photo
  final Localized instruction;
  final String? unit;
}

class InspectionResult {
  const InspectionResult({
    required this.observations,
    required this.requests,
    required this.modelVersion,
    this.recorded = false,
    this.mode = 'mock',
    this.recordedAt,
    this.unsupported = const [],
  });

  final List<Observation> observations;
  final List<EvidenceRequest> requests;
  final String modelVersion;

  /// live | recorded | mock | fallback (AiMeta.mode). Only live is a fresh
  /// model answer; the others are labelled in the interface.
  final String mode;
  final DateTime? recordedAt;

  /// Topics the AI heard that are outside the feature registry (e.g. elevator).
  final List<String> unsupported;

  /// True when this is a recorded or fixture response, not live inference.
  /// The interface must say so (work plan, fallback hierarchy).
  final bool recorded;
}

enum ChecklistPriority { criticalBarrier, criticalGap, evidenceGap, preferred }

enum ChecklistStatus { open, resubmitted, reviewed, resolved }

class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.featureId,
    required this.priority,
    required this.status,
    required this.issue,
    required this.action,
    required this.evidence,
    this.guidelineId,
    this.reference,
  });

  final String id;
  final String featureId;
  final ChecklistPriority priority;
  final ChecklistStatus status;
  final Localized issue;
  final Localized action;
  final Localized evidence;
  final String? guidelineId;
  final String?
      reference; // e.g. "ADA2010 404.2.3 (external reference, to validate)"
}

/// Evidence waiting for an independent moderator.
class PendingEvidence {
  const PendingEvidence({
    required this.id,
    required this.venueId,
    required this.venueName,
    required this.featureId,
    required this.kind,
    required this.submittedBy,
    required this.submitterRole,
    required this.submittedAt,
    this.value,
    this.unit,
    this.measuredOn,
    this.note,
    this.observation,
    this.hasPhoto = false,
    this.polarity,
    this.photoPath,
    this.quote,
    this.rating,
    this.text,
  });

  final String id;
  final String venueId;
  final String venueName;
  final String featureId;
  final String kind; // measurement | observation | review
  final String submittedBy;
  final String submitterRole; // owner | citizen
  final DateTime submittedAt;
  final num? value;
  final String? unit;
  final DateTime? measuredOn;
  final String? note;
  final String? observation;
  final bool hasPhoto;

  /// positive | negative | uncertain for AI findings.
  final String? polarity;

  /// Storage path of the photo (moderators may read it).
  final String? photoPath;
  final String? quote;

  /// kind == review: the experience review waiting to be published.
  final int? rating;
  final String? text;
}

enum ModerationDecision { approve, reject }

class AuditEvent {
  const AuditEvent({
    required this.actorId,
    required this.action,
    required this.targetId,
    required this.timestamp,
    required this.reason,
    this.priorState,
    this.newState,
  });

  final String actorId;
  final String action;
  final String targetId;
  final DateTime timestamp;
  final String reason;
  final EvidenceState? priorState;
  final EvidenceState? newState;
}

/// Scoped recognition: only criteria that passed verification, with dates.
class Recognition {
  const Recognition(
      {required this.criteria,
      required this.verifiedAt,
      required this.expiresAt,
      this.id});
  final List<VenueFeature> criteria;
  final DateTime verifiedAt;
  final DateTime expiresAt;

  /// Issued by a moderator (needed to revoke it).
  final String? id;

  bool activeAt(DateTime now) => expiresAt.isAfter(now);
}
