import 'package:flutter/material.dart';

import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';

StatusStyle priorityStyle(ChecklistPriority p) => switch (p) {
      ChecklistPriority.criticalBarrier =>
        const StatusStyle(Tokens.noFg, Tokens.noBg, Icons.block_rounded),
      ChecklistPriority.criticalGap => const StatusStyle(
          Tokens.waitFg, Tokens.waitBg, Icons.priority_high_rounded),
      ChecklistPriority.preferred => const StatusStyle(
          Tokens.unkFg, Tokens.unkBg, Icons.trending_up_rounded),
    };

StatusStyle checklistStatusStyle(ChecklistStatus st) => switch (st) {
      ChecklistStatus.resolved =>
        const StatusStyle(Tokens.okFg, Tokens.okBg, Icons.verified_rounded),
      ChecklistStatus.resubmitted ||
      ChecklistStatus.reviewed =>
        const StatusStyle(
            Tokens.sea, Tokens.seaWash, Icons.hourglass_top_rounded),
      ChecklistStatus.open => const StatusStyle(
          Tokens.unkFg, Tokens.unkBg, Icons.radio_button_unchecked_rounded),
    };

/// One checklist item (spec page 8, checklist item contract): feature,
/// issue, action, priority, status, evidence needed and reference.
class ChecklistTile extends StatelessWidget {
  const ChecklistTile(
      {super.key, required this.item, this.onProvide, this.compact = false});
  final ChecklistItem item;
  final VoidCallback? onProvide;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final done = item.status == ChecklistStatus.resolved;
    final action = pickLang(item.action, s.lang);
    final evidence = pickLang(item.evidence, s.lang);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.radiusM),
        border: Border.all(color: Tokens.line, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (!done)
                StatusPill(
                    label: s.priority(item.priority),
                    style: priorityStyle(item.priority)),
              StatusPill(
                  label: s.status(item.status),
                  style: checklistStatusStyle(item.status)),
            ],
          ),
          const SizedBox(height: 10),
          Text(scope.registry.featureLabel(item.featureId, s.lang),
              style: t.titleMedium),
          const SizedBox(height: 2),
          Text(pickLang(item.issue, s.lang), style: t.bodyMedium),
          if (!done && !compact && action.isNotEmpty) ...[
            const SizedBox(height: 10),
            _Labeled(label: s.actionLabel, text: action),
          ],
          if (!done && !compact && evidence.isNotEmpty) ...[
            const SizedBox(height: 8),
            _Labeled(label: s.evidenceNeeded, text: evidence),
          ],
          if (!done && !compact && item.reference != null) ...[
            const SizedBox(height: 8),
            _Labeled(
                label: s.referenceLabel,
                text:
                    '${item.reference} (${item.guidelineId}). ${s.referenceNote}'),
          ],
          if (!done &&
              onProvide != null &&
              item.status == ChecklistStatus.open) ...[
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: onProvide,
                icon: const Icon(Icons.straighten_rounded),
                label: Text(s.provideEvidence),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Labeled extends StatelessWidget {
  const _Labeled({required this.label, required this.text});
  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.labelMedium?.copyWith(color: Tokens.inkSoft)),
          const SizedBox(height: 2),
          Text(text, style: t.bodyLarge?.copyWith(fontSize: 16)),
        ],
      ),
    );
  }
}

/// Shared helper so both the home preview and the full plan open the same
/// evidence form.
bool isMeasurable(String featureId) => featureId != 'quiet_hours';

SectionTitle checklistHeader(BuildContext context) {
  final s = S.of(context);
  return SectionTitle(s.checklistTitle, subtitle: s.checklistIntro);
}
