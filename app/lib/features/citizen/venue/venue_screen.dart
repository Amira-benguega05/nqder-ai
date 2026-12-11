import 'package:flutter/material.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/models/models.dart';
import '../../../core/state/app_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../contribute/contribute_screen.dart';

/// S3: venue detail. Compatibility reasons, then every fact with its source,
/// date and expiry, then community stars kept separate.
class VenueScreen extends StatefulWidget {
  const VenueScreen({super.key, required this.venueId, required this.filters});
  final String venueId;
  final SearchDraft filters;

  @override
  State<VenueScreen> createState() => _VenueScreenState();
}

class _VenueData {
  const _VenueData(this.venue, this.match);
  final Venue venue;
  final VenueMatch? match;
}

class _VenueScreenState extends State<VenueScreen> {
  Future<_VenueData>? _future;
  final Set<String> _requested = {};

  Future<_VenueData> _load() async {
    final repo = AppScope.of(context).repository;
    final venue = await repo.venue(widget.venueId);
    // Compatibility comes from the backend, never recomputed here.
    final matches = await repo.findMatches(
      widget.filters.copyWith(clearArea: true, clearCategory: true),
    );
    final match = matches.where((m) => m.venue.id == widget.venueId);
    return _VenueData(venue, match.isEmpty ? null : match.first);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<void> _request(String featureId) async {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await scope.repository
          .requestInformation(venueId: widget.venueId, featureId: featureId);
      setState(() => _requested.add(featureId));
      messenger.showSnackBar(SnackBar(content: Text(s.requestInfoSent)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(s.errorGeneric)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return FutureBuilder<_VenueData>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) {
          return NqderPage(
            title: '',
            body: ErrorView(onRetry: () => setState(() => _future = _load())),
          );
        }
        if (!snap.hasData) {
          return const NqderPage(title: '', body: Center(child: LoadingView()));
        }
        final data = snap.data!;
        final v = data.venue;
        return NqderPage(
          title: v.name,
          bottom: FilledButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ContributeScreen(venue: v),
            )),
            icon: const Icon(Icons.rate_review_outlined),
            label: Text(s.addReview),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: [
              _Header(venue: v),
              if (data.match != null && data.match!.reasons.isNotEmpty) ...[
                const SizedBox(height: 20),
                _Verdict(
                  match: data.match!,
                  requested: _requested,
                  onRequest: _request,
                ),
              ],
              const SizedBox(height: 28),
              SectionTitle(s.venueFacts, subtitle: s.venueFactsIntro),
              const SizedBox(height: 8),
              _Ledger(venue: v),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 18, color: Tokens.inkSoft),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(s.notCertification,
                          style: Theme.of(context).textTheme.bodyMedium)),
                ],
              ),
              const SizedBox(height: 28),
              _Community(venue: v),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.venue});
  final Venue venue;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(venue.name, style: t.displaySmall)),
        const SizedBox(height: 6),
        Text(
          '${scope.registry.categoryLabel(venue.type, s.lang)}${s.sep}${scope.registry.areaLabel(venue.areaId, s.lang)}',
          style: t.bodyLarge?.copyWith(color: Tokens.inkSoft),
        ),
        const SizedBox(height: 2),
        Text(venue.address, style: t.bodyMedium),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            RatingSummaryView(rating: venue.rating),
            if (venue.fictional) const FictionalTag(),
          ],
        ),
      ],
    );
  }
}

/// The match verdict and one line per need, with what is required and what
/// the evidence says.
class _Verdict extends StatelessWidget {
  const _Verdict(
      {required this.match, required this.requested, required this.onRequest});
  final VenueMatch match;
  final Set<String> requested;
  final ValueChanged<String> onRequest;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final style = StatusStyle.match(match.state);

    return Container(
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.radiusL),
        border: Border.all(color: style.fg, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Container(
              color: style.bg,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(style.icon, color: style.fg, size: 30),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.matchLabel(match.state),
                            style: t.titleLarge?.copyWith(color: style.fg)),
                        const SizedBox(height: 2),
                        Text(s.matchExplain(match.state),
                            style: t.bodyLarge?.copyWith(color: style.fg)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
            child: Semantics(
                header: true,
                child: Text(s.yourNeedsHere, style: t.titleMedium)),
          ),
          for (final r in match.reasons) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
              child: _NeedRow(
                reason: r,
                label: scope.registry.featureLabel(r.featureId, s.lang),
                requested: requested.contains(r.featureId),
                onRequest: r.outcome == ReasonOutcome.unknown &&
                        r.featureId != 'quiet_hours'
                    ? () => onRequest(r.featureId)
                    : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NeedRow extends StatelessWidget {
  const _NeedRow(
      {required this.reason,
      required this.label,
      required this.requested,
      this.onRequest});
  final MatchReason reason;
  final String label;
  final bool requested;
  final VoidCallback? onRequest;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final o = StatusStyle.outcome(reason.outcome);
    final kind = reason.essential ? s.levelEssential : s.levelPreferred;

    final details = <String>[
      if (reason.required != null)
        '${s.required}: ≥ ${reason.required} ${reason.unit ?? 'cm'}',
      if (reason.value is num)
        '${s.measured}: ${reason.value} ${reason.unit ?? ''}'.trim(),
      s.stateLabel(reason.state),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: o.bg, shape: BoxShape.circle),
                child: Icon(o.icon, size: 18, color: o.fg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(TextSpan(children: [
                      TextSpan(text: label, style: t.titleMedium),
                      TextSpan(text: '  $kind', style: t.bodyMedium),
                    ])),
                    const SizedBox(height: 2),
                    Text(s.reasonLabel(reason),
                        style: TextStyle(
                            color: o.fg,
                            fontWeight: FontWeight.w600,
                            fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(details.join('. '), style: t.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (onRequest != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 40, top: 6),
            child: requested
                ? Row(children: [
                    const Icon(Icons.schedule_send_rounded,
                        size: 18, color: Tokens.inkSoft),
                    const SizedBox(width: 6),
                    Flexible(
                        child: Text(s.requestInfoSent, style: t.bodyMedium)),
                  ])
                : TextButton.icon(
                    onPressed: onRequest,
                    icon: const Icon(Icons.mark_email_unread_outlined),
                    label: Text(s.requestInfo),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  ),
          ),
      ],
    );
  }
}

/// The evidence ledger: every registry feature, with state, value, source and
/// dates. Unknown facts are listed, not hidden.
class _Ledger extends StatelessWidget {
  const _Ledger({required this.venue});
  final Venue venue;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final features = scope.registry.features;
    return Container(
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.radiusM),
        border: Border.all(color: Tokens.line, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < features.length; i++) ...[
            if (i > 0) const Divider(),
            _LedgerRow(def: features[i], fact: venue.feature(features[i].id)),
          ],
        ],
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({required this.def, required this.fact});
  final FeatureDef def;
  final VenueFeature fact;

  String? _value(S s) {
    final v = fact.value;
    if (v == null) return null;
    if (v is bool) return v ? s.yes : s.no;
    if (v is num) {
      final unit = fact.unit ?? def.unit ?? '';
      final m = s.methodLabel(fact.method);
      final shown = unit == 'steps' ? s.stepsCount(v.toInt()) : '$v $unit';
      return '$shown${m.isEmpty ? '' : '${s.sep}$m'}';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final now = DateTime.now();
    final state = fact.effectiveState(now);
    final style = StatusStyle.evidence(state);
    final value = _value(s);
    final note = pickLang(fact.note, s.lang);

    final dateLine = <String>[];
    if (fact.reviewedAt != null && fact.state.isVerified) {
      dateLine.add('${s.checked} ${formatDate(fact.reviewedAt!, s.lang)}');
      if (fact.validUntil != null) {
        dateLine.add(fact.validUntil!.isBefore(now)
            ? '${s.expired} ${formatDate(fact.validUntil!, s.lang)}'
            : '${s.validUntil} ${formatDate(fact.validUntil!, s.lang)}');
      }
    } else if (fact.capturedAt != null) {
      dateLine.add('${s.reported} ${formatDate(fact.capturedAt!, s.lang)}');
    }

    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(pickLang(def.labels, s.lang), style: t.titleMedium),
            const SizedBox(height: 8),
            StatusPill(label: s.stateLabelFor(def, state), style: style),
            if (value != null) ...[
              const SizedBox(height: 6),
              Text(value,
                  style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
            ],
            if (note.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(note, style: t.bodyLarge),
            ],
            if (state != EvidenceState.unknown) ...[
              const SizedBox(height: 6),
              Text(
                [s.sourceLabel(fact.sourceType), dateLine.join(s.sep)]
                    .where((x) => x.isNotEmpty)
                    .join('. '),
                style: t.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Community extends StatelessWidget {
  const _Community({required this.venue});
  final Venue venue;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(s.community, subtitle: s.ratingSeparate),
        const SizedBox(height: 4),
        RatingSummaryView(rating: venue.rating),
        const SizedBox(height: 12),
        if (venue.reviews.isEmpty) Text(s.noReviews, style: t.bodyLarge),
        for (final r in venue.reviews)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Tokens.surface,
              borderRadius: BorderRadius.circular(Tokens.radiusM),
              border: Border.all(color: Tokens.line),
            ),
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    label: s.starLabel(r.rating),
                    child: ExcludeSemantics(
                      child: Row(children: [
                        for (var i = 1; i <= 5; i++)
                          Icon(
                              i <= r.rating
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              size: 18,
                              color: const Color(0xFFB07800)),
                        if (r.visitDate != null) ...[
                          const SizedBox(width: 10),
                          Text(
                              '${s.visited} ${formatDate(r.visitDate!, s.lang)}',
                              style: t.bodyMedium),
                        ],
                      ]),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(r.text, style: t.bodyLarge),
                ],
              ),
            ),
          ),
        if (venue.contact != null) ...[
          const SizedBox(height: 16),
          MergeSemantics(
            child: Row(
              children: [
                const Icon(Icons.call_outlined, color: Tokens.sea),
                const SizedBox(width: 10),
                Text('${s.contact}: ', style: t.titleMedium),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(venue.contact!, style: t.bodyLarge),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
