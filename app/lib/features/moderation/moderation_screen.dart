import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/data/repository.dart';
import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';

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
      body: FutureBuilder<List<PendingEvidence>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done)
            return const LoadingView();
          if (snap.hasError) return ErrorView(onRetry: _reload);
          final items = snap.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: [
              Text(s.modSignedIn, style: t.bodyMedium),
              const SizedBox(height: 6),
              Text(s.modIntro, style: t.bodyLarge),
              const SizedBox(height: 20),
              if (items.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                      color: Tokens.unkBg,
                      borderRadius: BorderRadius.circular(Tokens.radiusM)),
                  child: Row(
                    children: [
                      const Icon(Icons.inbox_outlined, color: Tokens.unkFg),
                      const SizedBox(width: 12),
                      Expanded(child: Text(s.modEmpty, style: t.bodyLarge)),
                    ],
                  ),
                )
              else
                for (final e in items) ...[
                  _PendingCard(key: ValueKey(e.id), evidence: e),
                  const SizedBox(height: 12),
                ],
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

  @override
  void dispose() {
    _reason.dispose();
    _value.dispose();
    super.dispose();
  }

  Future<void> _decide(ModerationDecision d) async {
    setState(() => _tried = true);
    if (_reason.text.trim().isEmpty) return;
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
        value: widget.evidence.kind == 'measurement'
            ? num.tryParse(_value.text.replaceAll(',', '.'))
            : null,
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
        border: Border.all(color: Tokens.line, width: 1.5),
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
                    Tokens.sea, Tokens.seaWash, Icons.pending_actions_rounded),
              ),
              if (e.hasPhoto)
                StatusPill(
                  label: s.photoAttached,
                  style: const StatusStyle(
                      Tokens.unkFg, Tokens.unkBg, Icons.image_outlined),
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
            Text(s.obsLabel(e.observation!), style: t.bodyLarge),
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
          if (e.kind == 'measurement') ...[
            TextField(
              controller: _value,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                LengthLimitingTextInputFormatter(6)
              ],
              decoration: InputDecoration(
                  labelText: s.correctedValue, suffixText: e.unit),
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
            icon: const Icon(Icons.check_rounded),
            label: Text(s.approve),
            style: FilledButton.styleFrom(backgroundColor: Tokens.okFg),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _decide(ModerationDecision.reject),
            icon: const Icon(Icons.close_rounded),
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
