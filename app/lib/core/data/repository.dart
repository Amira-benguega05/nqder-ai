import 'dart:typed_data';

import '../models/models.dart';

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
