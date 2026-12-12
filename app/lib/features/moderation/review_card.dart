import 'package:flutter/material.dart';
import 'dart:typed_data';

import '../../core/data/remote_repository.dart';
import '../../core/data/repository.dart';
import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';

/// A pending experience review: publish (it then counts in the stars) or
/// reject, always with a reason for the audit trail.
class PendingReviewCard extends StatefulWidget {
  const PendingReviewCard({super.key, required this.review});
  final PendingEvidence review;

  @override
  State<PendingReviewCard> createState() => _PendingReviewCardState();
}

class _PendingReviewCardState extends State<PendingReviewCard> {
  final _reason = TextEditingController();
  bool _tried = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _decide(bool publish) async {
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
      await scope.repository.moderateReview(
        moderatorId: DemoAccounts.moderator,
        reviewId: widget.review.id,
        publish: publish,
        reason: _reason.text.trim(),
      );
      messenger.showSnackBar(SnackBar(
          content: Text(publish ? s.reviewPublished : s.reviewRejected)));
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
    final r = widget.review;
    final rating = r.rating ?? 0;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: Tokens.card(radius: Tokens.radiusM),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: StatusPill(
              label: s.reviewKind,
              style: const StatusStyle(
                  Tokens.sea, Tokens.seaWash, AppIcons.review),
            ),
          ),
          const SizedBox(height: 10),
          Text(r.venueName, style: t.titleMedium),
          const SizedBox(height: 4),
          Semantics(
            label: s.starLabel(rating),
            child: ExcludeSemantics(
              child: Row(children: [
                for (var i = 1; i <= 5; i++)
                  Icon(i <= rating ? AppIcons.star : AppIcons.starOutline,
                      size: 20, color: const Color(0xFFB07800)),
                if (r.measuredOn != null) ...[
                  const SizedBox(width: 10),
                  Text('${s.visited} ${formatDate(r.measuredOn!, s.lang)}',
                      style: t.bodyMedium),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Text(r.text ?? '', style: t.bodyLarge),
          if (r.photoPath != null && scope.repository is RemoteRepository) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(Tokens.radiusM),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: FutureBuilder<List<int>?>(
                  future: (scope.repository as RemoteRepository)
                      .photoBytes(r.photoPath!),
                  builder: (context, snap) => snap.data == null
                      ? const ColoredBox(color: Tokens.sand)
                      : Image.memory(Uint8List.fromList(snap.data!),
                          fit: BoxFit.cover),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _reason,
            minLines: 1,
            maxLines: 3,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: s.decisionReason,
              hintText: s.reviewReasonHint,
              errorText: _tried && _reason.text.trim().isEmpty
                  ? s.reasonRequired
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : () => _decide(true),
            icon: const Icon(AppIcons.check),
            label: Text(s.publishReview),
            style: FilledButton.styleFrom(backgroundColor: Tokens.okFg),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _decide(false),
            icon: const Icon(AppIcons.close),
            label: Text(s.reject),
            style: OutlinedButton.styleFrom(foregroundColor: Tokens.noFg),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Semantics(
                liveRegion: true,
                child: Text(_error!,
                    style: const TextStyle(color: Tokens.noFg, fontSize: 15))),
          ],
        ],
      ),
    );
  }
}
