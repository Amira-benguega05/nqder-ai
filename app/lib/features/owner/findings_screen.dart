import 'package:flutter/material.dart';

import '../../core/data/repository.dart';
import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import 'follow_up_screen.dart';

/// S4 step 2: what the AI saw, labelled as unverified, with source, quote
/// and uncertainty. The owner can remove a wrong finding before sending.
/// Missing dimensions are asked for, never guessed.
class FindingsScreen extends StatefulWidget {
  const FindingsScreen({super.key, required this.venue, required this.result});
  final Venue venue;
  final InspectionResult result;

  @override
  State<FindingsScreen> createState() => _FindingsScreenState();
}

class _FindingsScreenState extends State<FindingsScreen> {
  late final List<bool> _keep =
      List.filled(widget.result.observations.length, true);
  final Set<String> _provided = {};
  bool _sending = false;
  bool _sent = false;
  String? _error;

  Future<void> _submit() async {
    final scope = AppScope.of(context);
    final kept = [
      for (var i = 0; i < _keep.length; i++)
        if (_keep[i]) widget.result.observations[i],
    ];
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await scope.repository.submitObservations(
        ownerId: DemoAccounts.owner,
        venueId: widget.venue.id,
        observations: kept,
      );
      scope.changes.bump();
      if (!mounted) return;
      setState(() => _sent = true);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(S.of(context).findingsSent)));
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = S.of(context).errorGeneric);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final r = widget.result;
    final anyKept = _keep.any((k) => k);

    return NqderPage(
      title: s.findingsTitle,
      bottom: _sent
          ? OutlinedButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.check_rounded),
              label: Text(s.ownerTitle),
            )
          : FilledButton.icon(
              onPressed: _sending || !anyKept ? null : _submit,
              icon: _sending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white))
                  : const Icon(Icons.send_rounded),
              label: Text(_sending ? s.submitting : s.submitFindings),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Text(widget.venue.name, style: t.bodyMedium),
          const SizedBox(height: 12),
          _Banner(
              icon: Icons.auto_awesome_outlined,
              text: s.aiLabel,
              fg: Tokens.waitFg,
              bg: Tokens.waitBg),
          if (r.recorded) ...[
            const SizedBox(height: 8),
            _Banner(
              icon: Icons.science_outlined,
              text: '${s.recordedBadge} (${r.modelVersion})',
              fg: Tokens.unkFg,
              bg: Tokens.unkBg,
            ),
          ],
          const SizedBox(height: 20),
          if (r.observations.isEmpty)
            Text(s.noFindings, style: t.bodyLarge)
          else
            for (var i = 0; i < r.observations.length; i++) ...[
              _ObservationCard(
                obs: r.observations[i],
                kept: _keep[i],
                locked: _sent,
                onChanged: (v) => setState(() => _keep[i] = v),
              ),
              const SizedBox(height: 10),
            ],
          if (r.requests.isNotEmpty) ...[
            const SizedBox(height: 14),
            SectionTitle(s.requestsTitle),
            for (final req in r.requests) ...[
              _RequestTile(
                req: req,
                done: _provided.contains('${req.featureId}/${req.kind}'),
                onProvide: () async {
                  final ok = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FollowUpScreen(
                        venue: widget.venue,
                        featureId: req.featureId,
                        kind: req.kind,
                        instruction: req.instruction,
                        unit: req.unit ?? 'cm',
                      ),
                    ),
                  );
                  if (ok == true)
                    setState(
                        () => _provided.add('${req.featureId}/${req.kind}'));
                },
              ),
              const SizedBox(height: 10),
            ],
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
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

class _Banner extends StatelessWidget {
  const _Banner(
      {required this.icon,
      required this.text,
      required this.fg,
      required this.bg});
  final IconData icon;
  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: bg, borderRadius: BorderRadius.circular(Tokens.radiusM)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg),
          const SizedBox(width: 10),
          Expanded(
              child: Text(text,
                  style: TextStyle(
                      color: fg,
                      fontSize: 15,
                      height: 1.4,
                      fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }
}

class _ObservationCard extends StatelessWidget {
  const _ObservationCard(
      {required this.obs,
      required this.kept,
      required this.locked,
      required this.onChanged});
  final Observation obs;
  final bool kept;
  final bool locked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final uncertainty = pickLang(obs.uncertainty, s.lang);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: kept ? 1 : 0.55,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        decoration: BoxDecoration(
          color: Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.radiusM),
          border: Border.all(color: Tokens.line, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                    obs.source == 'photo'
                        ? Icons.image_outlined
                        : Icons.format_quote_rounded,
                    size: 18,
                    color: Tokens.inkSoft),
                const SizedBox(width: 6),
                Text(s.obsSource(obs.source),
                    style: t.labelMedium?.copyWith(color: Tokens.inkSoft)),
              ],
            ),
            const SizedBox(height: 6),
            Text(scope.registry.featureLabel(obs.featureId, s.lang),
                style: t.titleMedium),
            Text(s.obsLabel(obs.observation),
                style: t.bodyLarge?.copyWith(fontSize: 16)),
            if (obs.quote != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsetsDirectional.only(start: 10),
                decoration: const BoxDecoration(
                  border: BorderDirectional(
                      start: BorderSide(color: Tokens.sea, width: 3)),
                ),
                child: Text('“${obs.quote}”',
                    style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
              ),
            ],
            if (uncertainty.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('${s.notEstablished}: $uncertainty', style: t.bodyMedium),
            ],
            if (!kept) ...[
              const SizedBox(height: 6),
              Text(s.discarded,
                  style: t.bodyMedium?.copyWith(color: Tokens.noFg)),
            ],
            if (!locked) ...[
              const SizedBox(height: 10),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                      value: true,
                      label: Text(s.keepFinding),
                      icon: const Icon(Icons.check_rounded)),
                  ButtonSegment(
                      value: false,
                      label: Text(s.discardFinding),
                      icon: const Icon(Icons.close_rounded)),
                ],
                selected: {kept},
                showSelectedIcon: false,
                onSelectionChanged: (v) => onChanged(v.first),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile(
      {required this.req, required this.done, required this.onProvide});
  final EvidenceRequest req;
  final bool done;
  final VoidCallback onProvide;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        color: done ? Tokens.seaWash : Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.radiusM),
        border: Border.all(color: Tokens.line, width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
              req.kind == 'measurement'
                  ? Icons.straighten_rounded
                  : Icons.add_a_photo_outlined,
              color: Tokens.sea),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${scope.registry.featureLabel(req.featureId, s.lang)}${s.sep}${req.kind == 'measurement' ? s.kindMeasurement : s.kindPhoto}',
                  style: t.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(pickLang(req.instruction, s.lang), style: t.bodyMedium),
                const SizedBox(height: 8),
                if (done)
                  Row(
                    children: [
                      const Icon(Icons.hourglass_top_rounded,
                          size: 18, color: Tokens.sea),
                      const SizedBox(width: 6),
                      Text(s.provided,
                          style: t.bodyMedium?.copyWith(color: Tokens.seaDeep)),
                    ],
                  )
                else
                  OutlinedButton(onPressed: onProvide, child: Text(s.provide)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
