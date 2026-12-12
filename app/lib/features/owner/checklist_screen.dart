import 'package:flutter/material.dart';

import '../../core/data/repository.dart';
import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/widgets/common.dart';
import '../../core/theme/app_theme.dart';
import 'checklist_tile.dart';
import 'follow_up_screen.dart';

/// S5: the full improvement plan, critical items first, verified last.
class ChecklistScreen extends StatefulWidget {
  const ChecklistScreen({super.key, required this.venue});
  final Venue venue;

  @override
  State<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends State<ChecklistScreen> {
  Future<List<ChecklistItem>>? _future;
  DataChanges? _changes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final changes = AppScope.of(context).changes;
    if (_changes != changes) {
      _changes?.removeListener(_reload);
      _changes = changes..addListener(_reload);
    }
    _future ??= AppScope.of(context).repository.checklist(widget.venue.id);
  }

  @override
  void dispose() {
    _changes?.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (mounted) {
      setState(() =>
          _future = AppScope.of(context).repository.checklist(widget.venue.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    return NqderPage(
      title: s.checklistTitle,
      large: true,
      body: FutureBuilder<List<ChecklistItem>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done)
            return const LoadingView();
          if (snap.hasError) return ErrorView(onRetry: _reload);
          final items = snap.data!;
          final open =
              items.where((i) => i.status != ChecklistStatus.resolved).toList();
          final done =
              items.where((i) => i.status == ChecklistStatus.resolved).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(
                Space.xxl, Space.s, Space.xxl, Space.xxxl),
            children: [
              Text(s.checklistIntro,
                  style: t.bodyLarge?.copyWith(color: Tokens.inkSoft)),
              const SizedBox(height: Space.xl),
              ChecklistList(
                items: open,
                onProvide: (item) => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FollowUpScreen(
                      venue: widget.venue,
                      featureId: item.featureId,
                      kind: evidenceKindFor(context, item.featureId),
                      unit: unitFor(context, item.featureId),
                      instruction: item.evidence,
                    ),
                  ),
                ),
              ),
              if (done.isNotEmpty) ...[
                const SizedBox(height: Space.xxxl),
                SectionTitle(s.doneSection),
                ChecklistList(items: done, onProvide: (_) {}),
              ],
              const SizedBox(height: Space.xl),
              Text(s.notCertification, style: t.bodyMedium),
            ],
          );
        },
      ),
    );
  }
}
