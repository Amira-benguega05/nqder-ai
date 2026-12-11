import 'package:flutter/material.dart';

import '../../core/data/repository.dart';
import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/widgets/common.dart';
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
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: [
              Text(widget.venue.name, style: t.bodyMedium),
              const SizedBox(height: 8),
              checklistHeader(context),
              for (final item in open) ...[
                ChecklistTile(
                  item: item,
                  onProvide: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FollowUpScreen(
                        venue: widget.venue,
                        featureId: item.featureId,
                        kind: item.featureId == 'door_clearance'
                            ? 'measurement'
                            : 'photo',
                        instruction: item.evidence,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (done.isNotEmpty) ...[
                const SizedBox(height: 12),
                SectionTitle(s.doneSection),
                for (final item in done) ...[
                  ChecklistTile(item: item, compact: true),
                  const SizedBox(height: 10),
                ],
              ],
              const SizedBox(height: 8),
              Text(s.notCertification, style: t.bodyMedium),
            ],
          );
        },
      ),
    );
  }
}
