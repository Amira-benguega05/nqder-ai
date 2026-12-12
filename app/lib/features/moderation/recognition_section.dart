import 'package:flutter/material.dart';

import '../../core/data/fixture_repository.dart';
import '../../core/data/repository.dart';
import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feature_icon.dart';

/// Moderator: issue or revoke the scoped recognition of each venue.
class RecognitionSection extends StatefulWidget {
  const RecognitionSection({super.key});

  @override
  State<RecognitionSection> createState() => _RecognitionSectionState();
}

class _VenueRec {
  const _VenueRec(this.venue, this.recognition);
  final Venue venue;
  final Recognition? recognition;
}

class _RecognitionSectionState extends State<RecognitionSection> {
  Future<List<_VenueRec>>? _future;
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

  Future<List<_VenueRec>> _load() async {
    final repo = AppScope.of(context).repository;
    final all = await repo.findMatches(const SearchDraft());
    return [
      for (final m in all)
        _VenueRec(
            await repo.venue(m.venue.id), await repo.recognition(m.venue.id)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
            header: true,
            child: Text(s.recognitionsTitle, style: t.titleLarge)),
        const SizedBox(height: Space.xs),
        Text(s.recognitionsIntro, style: t.bodyMedium),
        const SizedBox(height: Space.l),
        FutureBuilder<List<_VenueRec>>(
          future: _future,
          builder: (context, snap) {
            if (snap.hasError) return ErrorView(onRetry: _reload);
            if (!snap.hasData) return const LoadingView();
            final list = snap.data!;
            return Container(
              decoration: Tokens.card(),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < list.length; i++) ...[
                    if (i > 0) const Divider(indent: Space.l),
                    _VenueRow(item: list[i], onChanged: _reload),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _VenueRow extends StatelessWidget {
  const _VenueRow({required this.item, required this.onChanged});
  final _VenueRec item;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final rec = item.recognition;
    final sub = rec == null
        ? s.recognitionNoneShort
        : s.activeUntil(formatDate(rec.expiresAt, s.lang));
    return Semantics(
      button: true,
      label: '${item.venue.name}, $sub',
      excludeSemantics: true,
      child: InkWell(
        onTap: () async {
          await showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => _RecognitionSheet(item: item),
          );
          onChanged();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: Space.l, vertical: Space.m),
          child: Row(
            children: [
              Icon(rec == null ? AppIcons.medal : AppIcons.medalFill,
                  color: rec == null ? Tokens.inkSoft : Tokens.okFg),
              const SizedBox(width: Space.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.venue.name,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: Tokens.ink)),
                    Text(sub,
                        style: TextStyle(
                            fontSize: 13,
                            color: rec == null ? Tokens.inkSoft : Tokens.okFg,
                            fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
              const Icon(AppIcons.next, size: 18, color: Tokens.inkSoft),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecognitionSheet extends StatefulWidget {
  const _RecognitionSheet({required this.item});
  final _VenueRec item;

  @override
  State<_RecognitionSheet> createState() => _RecognitionSheetState();
}

class _RecognitionSheetState extends State<_RecognitionSheet> {
  final _reason = TextEditingController();
  late final List<VenueFeature> _eligible =
      FixtureRepository.recognitionOf(widget.item.venue, DateTime.now())
              ?.criteria ??
          const [];
  late final Set<String> _scope = {for (final f in _eligible) f.featureId};
  bool _tried = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _tried = true);
    if (_reason.text.trim().isEmpty) return;
    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      scope.changes.bump();
      nav.pop();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = S.of(context).errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final rec = widget.item.recognition;
    final v = widget.item.venue;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(Space.xxl, 0, Space.xxl,
            Space.xxl + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(v.name, style: t.headlineSmall),
            const SizedBox(height: Space.s),
            if (rec != null) ...[
              Text(
                s.recognitionText(
                  formatDate(rec.verifiedAt, s.lang),
                  rec.criteria
                      .map(
                          (c) => app.registry.featureLabel(c.featureId, s.lang))
                      .join(s.sep),
                  formatDate(rec.expiresAt, s.lang),
                ),
                style: t.bodyLarge,
              ),
            ] else ...[
              Text(s.scopeLabel,
                  style: t.labelMedium?.copyWith(color: Tokens.inkSoft)),
              const SizedBox(height: Space.s),
              if (_eligible.isEmpty)
                Text(s.eligibleNone, style: t.bodyLarge)
              else
                for (final f in _eligible)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _scope.contains(f.featureId),
                    onChanged: (on) => setState(() => on == true
                        ? _scope.add(f.featureId)
                        : _scope.remove(f.featureId)),
                    secondary:
                        Icon(featureIcon(f.featureId), color: Tokens.ink),
                    title: Text(app.registry.featureLabel(f.featureId, s.lang)),
                    subtitle: f.validUntil == null
                        ? null
                        : Text(
                            '${s.validUntil} ${formatDate(f.validUntil!, s.lang)}'),
                  ),
            ],
            if (rec != null || _eligible.isNotEmpty) ...[
              const SizedBox(height: Space.l),
              TextField(
                controller: _reason,
                minLines: 1,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: s.decisionReason,
                  errorText: _tried && _reason.text.trim().isEmpty
                      ? s.reasonRequired
                      : null,
                ),
              ),
              const SizedBox(height: Space.l),
              if (rec != null)
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _run(
                            () => app.repository.revokeRecognition(
                                moderatorId: DemoAccounts.moderator,
                                recognitionId: rec.id ?? '',
                                reason: _reason.text.trim()),
                            s.recognitionRevoked,
                          ),
                  icon: const Icon(AppIcons.close),
                  label: Text(s.revokeRecognition),
                  style: OutlinedButton.styleFrom(foregroundColor: Tokens.noFg),
                )
              else
                FilledButton.icon(
                  onPressed: _busy || _scope.isEmpty
                      ? null
                      : () => _run(
                            () => app.repository.issueRecognition(
                                moderatorId: DemoAccounts.moderator,
                                venueId: v.id,
                                scope: _scope.toList(),
                                reason: _reason.text.trim()),
                            s.recognitionIssued,
                          ),
                  icon: const Icon(AppIcons.medalFill),
                  label: Text(s.issueRecognition),
                ),
            ],
            if (_error != null) ...[
              const SizedBox(height: Space.m),
              Text(_error!,
                  style: const TextStyle(color: Tokens.noFg, fontSize: 15)),
            ],
            const SizedBox(height: Space.s),
            Text(s.notCertification, style: t.bodyMedium),
          ],
        ),
      ),
    );
  }
}
