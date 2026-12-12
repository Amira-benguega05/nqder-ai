import 'package:flutter/material.dart';

import '../../core/data/repository.dart';
import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../auth/sign_in_screen.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/venue_photo.dart';
import 'checklist_screen.dart';
import 'checklist_tile.dart';
import 'follow_up_screen.dart';
import 'inspection_screen.dart';
import 'venue_profile_screen.dart';
import '../../core/theme/app_icons.dart';

/// Establishment home: the owner's venue, how much is verified, the top of
/// the improvement plan and the scoped recognition (spec S4 and S5).
class OwnerHomeScreen extends StatefulWidget {
  const OwnerHomeScreen({super.key});

  @override
  State<OwnerHomeScreen> createState() => _OwnerHomeScreenState();
}

class _OwnerData {
  const _OwnerData(this.venue, this.checklist, this.recognition);
  final Venue? venue;
  final List<ChecklistItem> checklist;
  final Recognition? recognition;
}

class _OwnerHomeScreenState extends State<OwnerHomeScreen> {
  Future<_OwnerData>? _future;
  DataChanges? _changes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final changes = AppScope.of(context).changes;
    if (_changes != changes) {
      _changes?.removeListener(_reload);
      _changes = changes..addListener(_reload);
    }
    _future ??= _load();
  }

  @override
  void dispose() {
    _changes?.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (mounted) setState(() => _future = _load());
  }

  Future<_OwnerData> _load() async {
    final repo = AppScope.of(context).repository;
    final venues = await repo.ownedVenues(DemoAccounts.owner);
    if (venues.isEmpty) return const _OwnerData(null, [], null);
    final v = await repo.venue(venues.first.id);
    final items = await repo.checklist(v.id);
    final rec = await repo.recognition(v.id);
    return _OwnerData(v, items, rec);
  }

  Future<void> _provide(Venue v, ChecklistItem item) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FollowUpScreen(
          venue: v,
          featureId: item.featureId,
          kind: evidenceKindFor(context, item.featureId),
          unit: unitFor(context, item.featureId),
          instruction: item.evidence,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return NqderPage(
      title: s.ownerTitle,
      large: true,
      actions: const [SignOutButton()],
      body: FutureBuilder<_OwnerData>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done)
            return const LoadingView();
          if (snap.hasError) return ErrorView(onRetry: _reload);
          final d = snap.data!;
          if (d.venue == null) return Center(child: Text(s.noOwnedVenue));
          return _OwnerBody(data: d, onProvide: (i) => _provide(d.venue!, i));
        },
      ),
    );
  }
}

class _OwnerBody extends StatelessWidget {
  const _OwnerBody({required this.data, required this.onProvide});
  final _OwnerData data;
  final void Function(ChecklistItem) onProvide;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final v = data.venue!;
    final open = data.checklist
        .where((i) => i.status != ChecklistStatus.resolved)
        .toList();
    final total = data.checklist.length;
    final verified = total - open.length;

    return ListView(
      padding:
          const EdgeInsets.fromLTRB(Space.xxl, Space.s, Space.xxl, Space.xxxl),
      children: [
        Text(
          scope.auth.isDemo
              ? s.ownerSignedIn(v.name)
              : s.signedInAs(scope.auth.user?.email ?? ''),
          style: t.bodyMedium,
        ),
        const SizedBox(height: 12),
        Container(
          decoration: Tokens.card(),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VenuePhoto(venueId: v.id, radius: 0, aspectRatio: 16 / 9),
              Padding(
                padding: const EdgeInsets.all(Space.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v.name, style: t.headlineSmall),
                    const SizedBox(height: 2),
                    Text(v.address, style: t.bodyMedium),
                    if (v.fictional) ...[
                      const SizedBox(height: 8),
                      const FictionalTag()
                    ],
                    const SizedBox(height: 16),
                    Semantics(
                      label: s.coverage(verified, total),
                      child: ExcludeSemantics(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.coverage(verified, total),
                                style: t.titleMedium),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: total == 0 ? 0 : verified / total,
                                minHeight: 10,
                                backgroundColor: Tokens.unkBg,
                                color: Tokens.okFg,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => InspectionScreen(venue: v)),
                        ),
                        icon: const Icon(AppIcons.camera),
                        label: Text(s.startInspection),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(s.inspectionIntro, style: t.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.xxxl),
        checklistHeader(context),
        ChecklistList(items: open.take(3).toList(), onProvide: onProvide),
        const SizedBox(height: Space.s),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ChecklistScreen(venue: v)),
            ),
            icon: const Icon(AppIcons.checklist),
            label: Text(s.seeChecklist),
          ),
        ),
        const SizedBox(height: 20),
        SectionTitle(s.recognitionTitle),
        if (data.recognition == null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: Space.l),
            decoration: BoxDecoration(
              color: Tokens.surface,
              borderRadius: BorderRadius.circular(Tokens.radiusM),
              boxShadow: Tokens.shadow,
            ),
            child: EmptyState(
              illustration: Illustration.noRecognition,
              title: s.recognitionNoneTitle,
              body: s.recognitionNone,
              compact: true,
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(Space.l),
            decoration: BoxDecoration(
              color: Tokens.okBg,
              borderRadius: BorderRadius.circular(Tokens.radiusM),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(AppIcons.medalFill, color: Tokens.okFg),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Text(
                    s.recognitionText(
                      formatDate(data.recognition!.verifiedAt, s.lang),
                      data.recognition!.criteria
                          .map((c) =>
                              scope.registry.featureLabel(c.featureId, s.lang))
                          .join(s.sep),
                      formatDate(data.recognition!.expiresAt, s.lang),
                    ),
                    style: t.bodyLarge?.copyWith(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        if (data.recognition != null) ...[
          const SizedBox(height: Space.s),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => VenueProfileScreen(
                      venue: v, recognition: data.recognition!),
                ),
              ),
              icon: const Icon(AppIcons.medal),
              label: Text(s.seeProfile),
            ),
          ),
        ],
        const SizedBox(height: Space.s),
        Text(s.notCertification, style: t.bodyMedium),
      ],
    );
  }
}
