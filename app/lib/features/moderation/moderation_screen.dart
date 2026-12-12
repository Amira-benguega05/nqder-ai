import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/data/remote_repository.dart';

import '../../core/data/repository.dart';
import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../auth/sign_in_screen.dart';
import 'recognition_section.dart';
import 'review_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/theme/app_icons.dart';

/// S6: minimal moderator view. Approve or reject pending evidence with a
/// required reason. The backend checks the role and refuses self-review.
class ModerationScreen extends StatefulWidget {
  const ModerationScreen({super.key});

  @override
  State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> {
  Future<List<PendingEvidence>>? _future;
  DataChanges? _changes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final changes = AppScope.of(context).changes;
    if (_changes != changes) {
      _changes?.removeListener(_reload);
      _changes = changes..addListener(_reload);
    }
    _future ??=
        AppScope.of(context).repository.pendingEvidence(DemoAccounts.moderator);
  }

  @override
  void dispose() {
    _changes?.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (mounted) {
      setState(() => _future = AppScope.of(context)
          .repository
          .pendingEvidence(DemoAccounts.moderator));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    return NqderPage(
      title: s.modTitle,
      large: true,
      actions: const [SignOutButton()],
      body: FutureBuilder<List<PendingEvidence>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done)
            return const LoadingView();
          if (snap.hasError) return ErrorView(onRetry: _reload);
          final items = snap.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(
                Space.xxl, Space.s, Space.xxl, Space.xxxl),
            children: [
              Text(
                  AppScope.of(context).auth.isDemo
                      ? s.modSignedIn
                      : s.signedInAs(
                          AppScope.of(context).auth.user?.email ?? ''),
                  style: t.bodyMedium),
              const SizedBox(height: 6),
              Text(s.modIntro, style: t.bodyLarge),
              const SizedBox(height: 20),
              if (items.isEmpty)
                EmptyState(
                  illustration: Illustration.emptyQueue,
                  title: s.modEmpty,
                  body: s.modEmptyBody,
                )
              else
                for (final e in items) ...[
                  if (e.kind == 'review')
                    PendingReviewCard(key: ValueKey(e.id), review: e)
                  else
                    _PendingCard(key: ValueKey(e.id), evidence: e),
                  const SizedBox(height: 12),
                ],
              const SizedBox(height: 40),
              const RecognitionSection(),
            ],
          );
        },
      ),
    );
  }
}

class _PendingCard extends StatefulWidget {
  const _PendingCard({super.key, required this.evidence});
  final PendingEvidence evidence;

  @override
  State<_PendingCard> createState() => _PendingCardState();
}

class _PendingCardState extends State<_PendingCard> {
  final _reason = TextEditingController();
  late final _value =
      TextEditingController(text: widget.evidence.value?.toString() ?? '');
  bool _tried = false;
  bool _busy = false;
  String? _error;

  /// Present or absent, for yes/no features (from the finding's polarity).
  late bool? _present = switch (widget.evidence.polarity) {
    'positive' => true,
    'negative' => false,
    _ => null,
  };

  String _type(BuildContext context) {
    final f = AppScope.of(context)
        .registry
        .features
        .where((f) => f.id == widget.evidence.featureId);
    return f.isEmpty ? 'boolean' : f.first.type;
  }

  bool _numeric(BuildContext context) => _type(context) == 'numeric';
  bool _yesNo(BuildContext context) =>
      widget.evidence.kind != 'measurement' &&
      (_type(context) == 'boolean' || _type(context) == 'composite');

  @override
  void dispose() {
    _reason.dispose();
    _value.dispose();
    super.dispose();
  }

  Future<void> _decide(ModerationDecision d) async {
    setState(() => _tried = true);
    if (_reason.text.trim().isEmpty) return;
    final value = _numeric(context)
        ? num.tryParse(_value.text.replaceAll(',', '.'))
        : null;
    if (d == ModerationDecision.approve) {
      if (_numeric(context) && value == null) return;
      if (_yesNo(context) && _present == null) return;
    }
    final scope = AppScope.of(context);
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final event = await scope.repository.moderate(
        moderatorId: DemoAccounts.moderator,
        evidenceId: widget.evidence.id,
        decision: d,
        value: value,
        present: _yesNo(context) ? _present : null,
        reason: _reason.text.trim(),
      );
      final when = formatDate(event.timestamp, s.lang);
      messenger.showSnackBar(SnackBar(
        content: Text(
            '${d == ModerationDecision.approve ? s.approvedMsg : s.rejectedMsg} ($when)'),
      ));
      scope.changes.bump();
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = s.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final e = widget.evidence;
    final reasonMissing = _tried && _reason.text.trim().isEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.radiusM),
        boxShadow: Tokens.shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              StatusPill(
                label: s.evidenceKind(e.kind),
                style: const StatusStyle(
                    Tokens.sea, Tokens.seaWash, AppIcons.pending),
              ),
              if (e.hasPhoto)
                StatusPill(
                  label: s.photoAttached,
                  style: const StatusStyle(
                      Tokens.unkFg, Tokens.unkBg, AppIcons.image),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(e.venueName, style: t.bodyMedium),
          Text(scope.registry.featureLabel(e.featureId, s.lang),
              style: t.titleMedium),
          const SizedBox(height: 4),
          if (e.value != null)
            Text('${e.value} ${e.unit ?? ''}', style: t.headlineSmall)
          else if (e.observation != null)
            Text(
                s.observationLabel(Observation(
                  featureId: e.featureId,
                  observation: e.observation!,
                  source: e.hasPhoto ? 'photo' : 'review',
                  polarity: e.polarity ?? 'uncertain',
                )),
                style: t.bodyLarge),
          const SizedBox(height: 6),
          Text(
            e.submitterRole == 'owner'
                ? s.submittedByOwnerOn(formatDate(e.submittedAt, s.lang))
                : s.submittedByOn(
                    e.submittedBy, formatDate(e.submittedAt, s.lang)),
            style: t.bodyMedium,
          ),
          if (e.measuredOn != null)
            Text('${s.measuredOnLabel}: ${formatDate(e.measuredOn!, s.lang)}',
                style: t.bodyMedium),
          if (e.note != null && e.note!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(e.note!,
                style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
          ],
          const SizedBox(height: 14),
          if (e.photoPath != null && scope.repository is RemoteRepository) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(Tokens.radiusM),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: FutureBuilder<List<int>?>(
                  future: (scope.repository as RemoteRepository)
                      .photoBytes(e.photoPath!),
                  builder: (context, snap) => snap.data == null
                      ? const ColoredBox(color: Tokens.sand)
                      : Image.memory(Uint8List.fromList(snap.data!),
                          fit: BoxFit.cover),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (e.quote != null && e.quote!.isNotEmpty) ...[
            Text('“${e.quote}”',
                style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
            const SizedBox(height: 10),
          ],
          if (_yesNo(context)) ...[
            Text(s.presenceLabel,
                style: t.labelMedium?.copyWith(color: Tokens.inkSoft)),
            const SizedBox(height: 6),
            Wrap(
              spacing: Space.s,
              children: [
                for (final v in [true, false])
                  ChoiceChip(
                    label: Text(v ? s.valuePresent : s.valueAbsent),
                    selected: _present == v,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _present == v ? Colors.white : Tokens.ink,
                    ),
                    onSelected: (_) => setState(() => _present = v),
                  ),
              ],
            ),
            if (_tried && _present == null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(s.presenceRequired,
                    style: const TextStyle(color: Tokens.noFg, fontSize: 14)),
              ),
            const SizedBox(height: 10),
          ],
          if (_numeric(context)) ...[
            TextField(
              controller: _value,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                LengthLimitingTextInputFormatter(6)
              ],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                  labelText: s.correctedValue,
                  suffixText: e.unit,
                  errorText: _tried &&
                          num.tryParse(_value.text.replaceAll(',', '.')) == null
                      ? s.valueRequired
                      : null),
            ),
            const SizedBox(height: 10),
          ],
          TextField(
            controller: _reason,
            minLines: 1,
            maxLines: 3,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: s.decisionReason,
              hintText: s.reasonHint,
              errorText: reasonMissing ? s.reasonRequired : null,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : () => _decide(ModerationDecision.approve),
            icon: const Icon(AppIcons.check),
            label: Text(s.approve),
            style: FilledButton.styleFrom(backgroundColor: Tokens.okFg),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _decide(ModerationDecision.reject),
            icon: const Icon(AppIcons.close),
            label: Text(s.reject),
            style: OutlinedButton.styleFrom(foregroundColor: Tokens.noFg),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(_error!,
                  style: const TextStyle(color: Tokens.noFg, fontSize: 15)),
            ),
          ],
        ],
      ),
    );
  }
}
