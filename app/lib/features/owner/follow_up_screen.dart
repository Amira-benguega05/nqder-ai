import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/data/repository.dart';
import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/evidence_photo_picker.dart';
import '../../core/theme/app_icons.dart';

/// EF-03: follow-up evidence the AI or the checklist asked for. A value with
/// its unit, the date measured, notes and an optional photo. Always pending.
class FollowUpScreen extends StatefulWidget {
  const FollowUpScreen({
    super.key,
    required this.venue,
    required this.featureId,
    required this.kind,
    this.instruction = const {},
    this.unit = 'cm',
    this.requestId,
  });

  final Venue venue;
  final String featureId;
  final String kind; // measurement | photo
  final Localized instruction;
  final String unit;

  /// The AI's follow-up request this answers, if any.
  final String? requestId;

  @override
  State<FollowUpScreen> createState() => _FollowUpScreenState();
}

class _FollowUpScreenState extends State<FollowUpScreen> {
  final _value = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = DateTime.now();
  EvidencePhoto? _photo;
  bool _tried = false;
  bool _sending = false;
  String? _error;

  bool get _measurement => widget.kind != 'photo';

  @override
  void dispose() {
    _value.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// A step count can be 0; a width cannot.
  num get _min => widget.unit == 'steps' ? 0 : 1;

  num? get _parsed => num.tryParse(_value.text.replaceAll(',', '.'));

  bool get _valid {
    if (_photo != null && !_photo!.consent) return false;
    if (_measurement) {
      final v = _parsed;
      return v != null && v >= _min && v <= 1000;
    }
    return _photo != null;
  }

  Future<void> _submit() async {
    setState(() => _tried = true);
    if (!_valid) return;
    final scope = AppScope.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      if (_measurement) {
        await scope.repository.submitMeasurement(
          ownerId: DemoAccounts.owner,
          venueId: widget.venue.id,
          featureId: widget.featureId,
          value: _parsed!,
          unit: widget.unit,
          measuredOn: _date,
          note: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          photo: _photo,
          requestId: widget.requestId,
        );
      } else {
        // A requested photo goes through the same inspection as any photo.
        await scope.repository.inspectContribution(
          venueId: widget.venue.id,
          section: sectionFor(widget.featureId),
          photo: _photo,
          reviewText: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        );
      }
      scope.changes.bump();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(S.of(context).measureSent)));
      Navigator.pop(context, true);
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
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final instruction = pickLang(widget.instruction, s.lang);

    return NqderPage(
      title: s.followTitle,
      bottom: FilledButton.icon(
        onPressed: _sending ? null : _submit,
        icon: _sending
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2.5, color: Colors.white))
            : const Icon(AppIcons.send),
        label: Text(_sending ? s.submitting : s.submitMeasure),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Space.xxl, Space.s, Space.xxl, Space.xxxl),
        children: [
          Text(widget.venue.name, style: t.bodyMedium),
          const SizedBox(height: 4),
          Text(scope.registry.featureLabel(widget.featureId, s.lang),
              style: t.headlineSmall),
          if (instruction.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: Tokens.seaWash,
                  borderRadius: BorderRadius.circular(Tokens.radiusM)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(AppIcons.ruler, color: Tokens.seaDeep),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(instruction,
                          style: t.bodyLarge?.copyWith(color: Tokens.seaDeep))),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (_measurement) ...[
            TextField(
              controller: _value,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                LengthLimitingTextInputFormatter(6)
              ],
              onChanged: (_) => setState(() {}),
              style: t.headlineSmall,
              decoration: InputDecoration(
                labelText: s.valueLabel,
                suffixText: widget.unit,
                errorText: _tried &&
                        (_parsed == null || _parsed! < _min || _parsed! > 1000)
                    ? s.valueInvalid
                    : null,
              ),
            ),
            const SizedBox(height: 12),
          ],
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            decoration: BoxDecoration(
              color: Tokens.surface,
              borderRadius: BorderRadius.circular(Tokens.radiusM),
              boxShadow: Tokens.shadow,
            ),
            child: Row(
              children: [
                const Icon(AppIcons.calendar, color: Tokens.inkSoft),
                const SizedBox(width: 12),
                Expanded(
                  child: MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.measuredOnLabel, style: t.bodyMedium),
                        Text(formatDate(_date, s.lang), style: t.titleMedium),
                      ],
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final now = DateTime.now();
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: now.subtract(const Duration(days: 90)),
                      lastDate: now,
                    );
                    if (d != null) setState(() => _date = d);
                  },
                  child: Text(s.changeDate),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
                labelText: s.notesLabel, alignLabelWithHint: true),
          ),
          const SizedBox(height: 20),
          SectionTitle(_measurement ? s.addEvidencePhoto : s.kindPhoto),
          EvidencePhotoPicker(
            showSection: false,
            showConsentError: _tried,
            onChanged: (p) => setState(() => _photo = p),
          ),
          const SizedBox(height: 20),
          _CannotVerify(text: s.ownerCannotVerify),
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

class _CannotVerify extends StatelessWidget {
  const _CannotVerify({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Tokens.unkBg,
          borderRadius: BorderRadius.circular(Tokens.radiusM)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(AppIcons.shield, color: Tokens.unkFg),
          const SizedBox(width: 10),
          Expanded(
              child: Text(text,
                  style: const TextStyle(
                      color: Tokens.ink, fontSize: 15, height: 1.4))),
        ],
      ),
    );
  }
}

/// The part of the venue a feature is checked in (inspection sections).
String sectionFor(String featureId) => switch (featureId) {
      'accessible_wc' => 'wc',
      'interior_circulation' || 'quiet_hours' => 'interior',
      'accessible_parking' => 'parking',
      'accessible_seating' => 'seating',
      _ => 'entrance',
    };
