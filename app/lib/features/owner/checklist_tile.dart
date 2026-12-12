import 'package:flutter/material.dart';

import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/feature_icon.dart';

StatusStyle priorityStyle(ChecklistPriority p) => switch (p) {
      ChecklistPriority.criticalBarrier =>
        const StatusStyle(Tokens.noFg, Tokens.noBg, AppIcons.blocked),
      ChecklistPriority.criticalGap =>
        const StatusStyle(Tokens.waitFg, Tokens.waitBg, AppIcons.priority),
      ChecklistPriority.evidenceGap =>
        const StatusStyle(Tokens.waitFg, Tokens.waitBg, AppIcons.help),
      ChecklistPriority.preferred =>
        const StatusStyle(Tokens.unkFg, Tokens.unkBg, AppIcons.trendUp),
    };

StatusStyle checklistStatusStyle(ChecklistStatus st) => switch (st) {
      ChecklistStatus.resolved =>
        const StatusStyle(Tokens.okFg, Tokens.okBg, AppIcons.verified),
      ChecklistStatus.resubmitted ||
      ChecklistStatus.reviewed =>
        const StatusStyle(Tokens.sea, Tokens.seaWash, AppIcons.pending),
      ChecklistStatus.open =>
        const StatusStyle(Tokens.unkFg, Tokens.unkBg, AppIcons.todo),
    };

/// One checklist item (spec page 8, checklist item contract): feature,
/// issue, action, priority, status, evidence needed and reference.
class ChecklistTile extends StatelessWidget {
  const ChecklistTile(
      {super.key,
      required this.item,
      this.onProvide,
      this.compact = false,
      this.bare = false});
  final ChecklistItem item;
  final VoidCallback? onProvide;
  final bool compact;

  /// No card chrome: used inside the detail sheet.
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final done = item.status == ChecklistStatus.resolved;
    final action = pickLang(item.action, s.lang);
    final evidence = pickLang(item.evidence, s.lang);

    return Container(
      padding:
          bare ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: bare
          ? null
          : BoxDecoration(
              color: Tokens.surface,
              borderRadius: BorderRadius.circular(Tokens.radiusM),
              boxShadow: Tokens.shadow,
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
              style: bare ? t.headlineSmall : t.titleMedium),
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
                icon: const Icon(AppIcons.ruler),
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

/// Numeric features (door width, steps...) get a measurement form; others
/// are answered with a photo.
String evidenceKindFor(BuildContext context, String featureId) {
  final f =
      AppScope.of(context).registry.features.where((f) => f.id == featureId);
  return f.isNotEmpty && f.first.type == 'numeric' ? 'measurement' : 'photo';
}

/// The registry unit of a feature (cm, steps), cm when none.
String unitFor(BuildContext context, String featureId) {
  final f =
      AppScope.of(context).registry.features.where((f) => f.id == featureId);
  return f.isNotEmpty ? (f.first.unit ?? 'cm') : 'cm';
}

/// Shared helper so both the home preview and the full plan open the same
/// evidence form.
bool isMeasurable(String featureId) => featureId != 'quiet_hours';

SectionTitle checklistHeader(BuildContext context) {
  final s = S.of(context);
  return SectionTitle(s.checklistTitle, subtitle: s.checklistIntro);
}

/// The plan as one quiet list: one line per item (what, priority, status).
/// Details, the reference and the action open in a sheet.
class ChecklistList extends StatelessWidget {
  const ChecklistList(
      {super.key, required this.items, required this.onProvide});
  final List<ChecklistItem> items;
  final void Function(ChecklistItem) onProvide;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: Tokens.card(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(indent: 72),
            _ChecklistRow(item: items[i], onProvide: () => onProvide(items[i])),
          ],
        ],
      ),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({required this.item, required this.onProvide});
  final ChecklistItem item;
  final VoidCallback onProvide;

  void _open(BuildContext context) {
    final s = S.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding:
              const EdgeInsets.fromLTRB(Space.xxl, 0, Space.xxl, Space.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChecklistTile(item: item, bare: true),
              if (item.status == ChecklistStatus.open) ...[
                const SizedBox(height: Space.xxl),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(sheet);
                    onProvide();
                  },
                  icon: const Icon(AppIcons.ruler),
                  label: Text(s.provideEvidence),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final done = item.status == ChecklistStatus.resolved;
    final pr = priorityStyle(item.priority);
    final st = checklistStatusStyle(item.status);
    final name = scope.registry.featureLabel(item.featureId, s.lang);
    final sub = done || item.status != ChecklistStatus.open
        ? s.status(item.status)
        : s.priority(item.priority);
    final subColor =
        done || item.status != ChecklistStatus.open ? st.fg : pr.fg;

    return Semantics(
      button: true,
      label: '$name, ${s.priority(item.priority)}, ${s.status(item.status)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => _open(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 68),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: Space.l, vertical: Space.m),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: Tokens.sand,
                      borderRadius: BorderRadius.circular(Tokens.radiusS)),
                  child: Icon(featureIcon(item.featureId),
                      color: Tokens.ink, size: 22),
                ),
                const SizedBox(width: Space.l),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: Tokens.ink,
                              height: 1.3)),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                              done || item.status != ChecklistStatus.open
                                  ? st.icon
                                  : pr.icon,
                              size: 14,
                              color: subColor),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(sub,
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: subColor)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(AppIcons.next, size: 18, color: Tokens.inkSoft),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
