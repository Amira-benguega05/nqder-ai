import 'package:flutter/material.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/models/models.dart';
import '../../../core/state/app_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/empty_state.dart';
import '../venue/venue_screen.dart';
import '../../../core/widgets/venue_photo.dart';
import '../../../core/theme/app_icons.dart';

/// Results grouped by compatibility. Ratings never move a venue between
/// groups: a five-star place with an unmet essential stays "not compatible".
class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key, required this.filters});
  final SearchDraft filters;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  Future<List<VenueMatch>>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= AppScope.of(context).repository.findMatches(widget.filters);
  }

  void _retry() => setState(() {
        _future = AppScope.of(context).repository.findMatches(widget.filters);
      });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return NqderPage(
      title: s.resultsTitle,
      body: FutureBuilder<List<VenueMatch>>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(onRetry: _retry);
          if (!snap.hasData) return const Center(child: LoadingView());
          final all = snap.data!;
          if (all.isEmpty) return _Empty();

          final groups = {
            for (final st in MatchState.values)
              st: all.where((m) => m.state == st).toList(),
          };

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: [
              Semantics(
                liveRegion: true,
                child: Text(s.resultsCount(all.length),
                    style: Theme.of(context).textTheme.bodyMedium),
              ),
              for (final st in MatchState.values)
                if (groups[st]!.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _GroupHeader(state: st, count: groups[st]!.length),
                  const SizedBox(height: 10),
                  for (final m in groups[st]!)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Space.xxl),
                      child: VenueCard(match: m, filters: widget.filters),
                    ),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.state, required this.count});
  final MatchState state;
  final int count;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final style = StatusStyle.match(state);
    final title = switch (state) {
      MatchState.matches => s.groupMatches,
      MatchState.needsConfirmation => s.groupConfirm,
      MatchState.incompatible => s.groupIncompatible,
    };
    return Semantics(
      header: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(style.icon, color: style.fg),
              const SizedBox(width: 8),
              Expanded(child: Text('$title ($count)', style: t.titleLarge)),
            ],
          ),
          if (state == MatchState.incompatible) ...[
            const SizedBox(height: 4),
            Text(s.groupIncompatibleHelp, style: t.bodyMedium),
          ],
        ],
      ),
    );
  }
}

/// Photo first, verdict on the photo, then name, place and stars.
class VenueCard extends StatelessWidget {
  const VenueCard({super.key, required this.match, required this.filters});
  final VenueMatch match;
  final SearchDraft filters;

  @override
  Widget build(BuildContext context) {
    return VenueTile(
        match: match,
        filters: filters,
        showVerdict: true,
        showReasons: true,
        aspectRatio: 16 / 10);
  }
}

class VenueTile extends StatelessWidget {
  const VenueTile({
    super.key,
    required this.match,
    required this.filters,
    this.showVerdict = true,
    this.showReasons = false,
    this.aspectRatio = 4 / 3,
  });
  final VenueMatch match;
  final SearchDraft filters;
  final bool showVerdict;
  final bool showReasons;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final v = match.venue;
    final style = StatusStyle.match(match.state);
    final place =
        '${scope.registry.categoryLabel(v.type, s.lang)}${s.sep}${scope.registry.areaLabel(v.areaId, s.lang)}';

    return Semantics(
      button: true,
      label: '${v.name}, ${showVerdict ? s.matchLabel(match.state) : ''}',
      child: InkWell(
        borderRadius: BorderRadius.circular(Tokens.radiusL),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => VenueScreen(venueId: v.id, filters: filters),
        )),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: aspectRatio,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  VenuePhoto(venueId: v.id),
                  if (showVerdict)
                    PositionedDirectional(
                      top: Space.m,
                      start: Space.m,
                      end: Space.m,
                      child: Align(
                        alignment: AlignmentDirectional.topStart,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                          decoration: BoxDecoration(
                            color: Tokens.surface,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: Tokens.shadow,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(style.icon, size: 18, color: style.fg),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(s.matchLabel(match.state),
                                    style: TextStyle(
                                        color: style.fg,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: Space.m),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(v.name,
                      style: t.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                if (v.rating.count > 0) ...[
                  const Icon(AppIcons.star, size: 16, color: Tokens.ink),
                  const SizedBox(width: 3),
                  Text(v.rating.mean.toStringAsFixed(1),
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: Tokens.ink)),
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(place,
                style: t.bodyMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            if (showReasons && match.reasons.isNotEmpty) ...[
              const SizedBox(height: Space.m),
              for (final r in match.reasons.take(3)) _ReasonLine(reason: r),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReasonLine extends StatelessWidget {
  const _ReasonLine({required this.reason});
  final MatchReason reason;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final style = StatusStyle.outcome(reason.outcome);
    final label = scope.registry.featureLabel(reason.featureId, s.lang);
    final kind = reason.essential ? s.levelEssential : s.levelPreferred;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: MergeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration:
                  BoxDecoration(color: style.bg, shape: BoxShape.circle),
              child: Icon(style.icon, size: 16, color: style.fg),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: label,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, color: Tokens.ink)),
                  TextSpan(
                      text: ' ($kind): ',
                      style: const TextStyle(color: Tokens.inkSoft)),
                  TextSpan(
                      text: s.reasonLabel(reason),
                      style: TextStyle(
                          color: style.fg, fontWeight: FontWeight.w600)),
                ]),
                style: const TextStyle(fontSize: 15, height: 1.4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: Space.xxl),
        child: EmptyState(
          illustration: Illustration.noResults,
          title: s.noResults,
          body: s.noResultsHelp,
          action: OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.searchTitle),
          ),
        ),
      ),
    );
  }
}
