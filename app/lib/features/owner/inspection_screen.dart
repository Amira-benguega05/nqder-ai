import 'package:flutter/material.dart';

import '../../core/data/repository.dart';
import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/evidence_photo_picker.dart';
import 'findings_screen.dart';
import '../../core/theme/app_icons.dart';

/// S4 step 1: pick a section, add a photo and/or a short text, consent once,
/// then ask the AI what it can see and what evidence is missing.
class InspectionScreen extends StatefulWidget {
  const InspectionScreen({super.key, required this.venue});
  final Venue venue;

  @override
  State<InspectionScreen> createState() => _InspectionScreenState();
}

class _InspectionScreenState extends State<InspectionScreen> {
  final _text = TextEditingController();
  String _section = 'entrance';
  EvidencePhoto? _photo;
  bool _consent = false;
  bool _tried = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _hasInput => _photo != null || _text.text.trim().isNotEmpty;

  Future<void> _analyze() async {
    setState(() => _tried = true);
    if (!_hasInput || !_consent) return;
    final repo = AppScope.of(context).repository;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await repo.inspectContribution(
        venueId: widget.venue.id,
        section: _section,
        photo: _photo,
        reviewText: _text.text.trim().isEmpty ? null : _text.text.trim(),
      );
      if (!mounted) return;
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) =>
                FindingsScreen(venue: widget.venue, result: result)),
      );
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
    final s = S.of(context);
    final t = Theme.of(context).textTheme;

    return NqderPage(
      title: s.inspectTitle,
      bottom: FilledButton.icon(
        onPressed: _busy ? null : _analyze,
        icon: _busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2.5, color: Colors.white))
            : const Icon(AppIcons.ai),
        label: Text(_busy ? s.analyzing : s.analyze),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Space.xxl, Space.s, Space.xxl, Space.xxxl),
        children: [
          Text(widget.venue.name, style: t.bodyMedium),
          const SizedBox(height: 6),
          Text(s.inspectionIntro, style: t.bodyLarge),
          const SizedBox(height: 20),
          SectionTitle(s.inspectSection),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sec in EvidencePhotoPicker.sections)
                ChoiceChip(
                  label: Text(s.section(sec)),
                  selected: _section == sec,
                  onSelected: (_) => setState(() => _section = sec),
                ),
            ],
          ),
          const SizedBox(height: 20),
          SectionTitle(s.photoOptional),
          EvidencePhotoPicker(
            showSection: false,
            showConsent: false,
            externalConsent: _consent,
            initialSection: _section,
            onChanged: (p) => setState(() => _photo = p),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _text,
            minLines: 3,
            maxLines: 6,
            maxLength: 1000,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: s.inspectReview,
              hintText: s.inspectReviewHint,
              alignLabelWithHint: true,
            ),
          ),
          if (_tried && !_hasInput)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(s.needInput,
                    style: const TextStyle(color: Tokens.noFg, fontSize: 15)),
              ),
            ),
          Container(
            decoration: BoxDecoration(
              color: Tokens.sand,
              borderRadius: BorderRadius.circular(Tokens.radiusM),
              border: _tried && !_consent
                  ? Border.all(color: Tokens.noFg, width: 1.5)
                  : null,
            ),
            child: CheckboxListTile(
              value: _consent,
              onChanged: (v) => setState(() => _consent = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(s.consentLabel),
              subtitle: Text(s.consentHelp),
            ),
          ),
          if (_tried && !_consent)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(s.inspectConsentRequired,
                  style: const TextStyle(color: Tokens.noFg, fontSize: 15)),
            ),
          if (_busy) ...[
            const SizedBox(height: 20),
            Semantics(liveRegion: true, child: LoadingView(label: s.analyzing)),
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
