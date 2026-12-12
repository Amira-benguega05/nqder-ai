import 'package:flutter/material.dart';

import '../../core/data/repository.dart';
import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import 'follow_up_screen.dart';
import '../../core/theme/app_icons.dart';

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
        discarded: [
          for (var i = 0; i < _keep.length; i++)
            if (!_keep[i]) widget.result.observations[i],
        ],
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
              icon: const Icon(AppIcons.check),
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
                  : const Icon(AppIcons.send),
              label: Text(_sending ? s.submitting : s.submitFindings),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Space.xxl, Space.s, Space.xxl, Space.xxxl),
        children: [
          Text(widget.venue.name, style: t.bodyMedium),
          const SizedBox(height: 12),
          _Banner(
              icon: AppIcons.ai,
              text: s.aiLabel,
              fg: Tokens.waitFg,
              bg: Tokens.waitBg),
          if (r.recorded || r.mode != 'live') ...[
            const SizedBox(height: 8),
            _Banner(
              icon: AppIcons.demo,
              text: r.mode == 'mock' && r.modelVersion == 'fixture-v1'
                  ? '${s.recordedBadge} (${r.modelVersion})'
                  : s.aiModeBadge(
                      r.mode,
                      r.recordedAt == null
                          ? null
                          : formatDate(r.recordedAt!, s.lang)),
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
                        requestId: req.id,
                        // Only numeric features take a measured value on the
                        // server; others (e.g. ramp) are answered with a photo.
                        kind: req.kind == 'measurement' &&
                                _numeric(context, req.featureId)
                            ? 'measurement'
                            : 'photo',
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
          if (r.unsupported.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(s.unsupportedTopics,
                style: t.labelMedium?.copyWith(color: Tokens.inkSoft)),
            const SizedBox(height: 6),
            Text(r.unsupported.join(s.sep), style: t.bodyMedium),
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

bool _numeric(BuildContext context, String featureId) {
  final f =
      AppScope.of(context).registry.features.where((f) => f.id == featureId);
  return f.isNotEmpty && f.first.type == 'numeric';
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
          color: Tokens.sand,
          borderRadius: BorderRadius.circular(Tokens.radiusL),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(obs.source == 'photo' ? AppIcons.image : AppIcons.quote,
                    size: 18, color: Tokens.inkSoft),
                const SizedBox(width: 6),
                Text(s.obsSource(obs.source),
                    style: t.labelMedium?.copyWith(color: Tokens.inkSoft)),
              ],
            ),
            const SizedBox(height: 6),
            Text(scope.registry.featureLabel(obs.featureId, s.lang),
                style: t.titleMedium),
            Text(s.observationLabel(obs),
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
            if (obs.cue != null && obs.cue!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('${s.seenOnPhoto}: ${obs.cue}', style: t.bodyMedium),
            ],
            if (!kept) ...[
              const SizedBox(height: 6),
              Text(s.discarded,
                  style: t.bodyMedium?.copyWith(color: Tokens.noFg)),
            ],
            if (!locked) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: Space.s,
                children: [
                  for (final keep in [true, false])
                    ChoiceChip(
                      avatar: Icon(keep ? AppIcons.check : AppIcons.close,
                          size: 16,
                          color: kept == keep ? Colors.white : Tokens.ink),
                      label: Text(keep ? s.keepFinding : s.discardFinding),
                      selected: kept == keep,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: kept == keep ? Colors.white : Tokens.ink,
                      ),
                      onSelected: (_) => onChanged(keep),
                    ),
                ],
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
        color: done ? Tokens.seaWash : Tokens.sand,
        borderRadius: BorderRadius.circular(Tokens.radiusM),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(req.kind == 'measurement' ? AppIcons.ruler : AppIcons.addPhoto,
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
                      const Icon(AppIcons.pending, size: 18, color: Tokens.sea),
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
