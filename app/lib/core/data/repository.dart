import 'dart:typed_data';

import '../models/models.dart';

export '../models/models.dart';

/// The only way screens talk to the backend. M2 provides the real
/// implementation (callable Functions); [FixtureRepository] stands in until
/// then. Matching and verification are always decided by the backend.
abstract class NqderRepository {
  Future<List<FeatureDef>> features();
  Future<List<Area>> areas();
  Future<List<Category>> categories();

  /// parseSearch: free text (Darja, French, Arabic, English) to draft filters.
  Future<SearchDraft> parseSearch(String query, List<Need> profile);

  /// findMatches: confirmed filters + needs to match state and reasons.
  Future<List<VenueMatch>> findMatches(SearchDraft filters);

  Future<Venue> venue(String venueId);

  /// submitReview: always returns a pending receipt, never a published review.
  Future<SubmissionReceipt> submitReview({
    required String venueId,
    required int rating,
    required String text,
    required DateTime visitDate,
    EvidencePhoto? photo,
  });

  /// Ask the establishment to document a missing feature.
  Future<SubmissionReceipt> requestInformation({
    required String venueId,
    required String featureId,
  });

  // ---------------------------------------------------------- establishment

  /// Venues the signed-in owner manages.
  Future<List<Venue>> ownedVenues(String ownerId);

  /// inspectContribution: photo and/or review to candidate observations,
  /// gaps and follow-up requests. Image and text are treated as data.
  Future<InspectionResult> inspectContribution({
    required String venueId,
    required String section,
    EvidencePhoto? photo,
    String? reviewText,
  });

  /// Sends the owner-corrected observations as pending candidates.
  Future<SubmissionReceipt> submitObservations({
    required String ownerId,
    required String venueId,
    required List<Observation> observations,
    List<Observation> discarded = const [],
  });

  /// Follow-up evidence: a measurement with unit, date and optional photo.
  /// Always pending: an owner can never verify their own evidence.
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
  });

  /// generateImprovements: prioritised checklist from current evidence.
  Future<List<ChecklistItem>> checklist(String venueId);

  /// Scoped recognition, only when criteria are verified; null otherwise.
  Future<Recognition?> recognition(String venueId);

  // ---------------------------------------------------------- moderation

  Future<List<PendingEvidence>> pendingEvidence(String moderatorId);

  /// moderateObservation: server checks the role and that the moderator is
  /// not the submitter, then updates state and writes an audit event.
  Future<AuditEvent> moderate({
    required String moderatorId,
    required String evidenceId,
    required ModerationDecision decision,
    num? value,

    /// For yes/no features when the evidence is uncertain: present or absent.
    bool? present,
    required String reason,
  });

  /// Publish or reject a pending experience review (moderator).
  Future<AuditEvent> moderateReview({
    required String moderatorId,
    required String reviewId,
    required bool publish,
    required String reason,
  });

  /// Scoped recognition (moderator): only checks verified available and
  /// still fresh; expires with the earliest of them.
  Future<Recognition> issueRecognition({
    required String moderatorId,
    required String venueId,
    required List<String> scope,
    required String reason,
  });

  Future<void> revokeRecognition({
    required String moderatorId,
    required String recognitionId,
    required String reason,
  });
}

/// Demo accounts until Firebase Auth is wired. Roles are enforced by the
/// backend, never by the app.
class DemoAccounts {
  static const owner = 'owner_cafe_atlas';
  static const moderator = 'moderator_demo';
}

/// A photo chosen by the person, with explicit consent and the venue section.
class EvidencePhoto {
  const EvidencePhoto({
    required this.bytes,
    required this.fileName,
    required this.section,
    required this.consent,
  });

  final Uint8List bytes;
  final String fileName;
  final String section; // entrance | interior | wc | parking | seating
  final bool consent;
}
