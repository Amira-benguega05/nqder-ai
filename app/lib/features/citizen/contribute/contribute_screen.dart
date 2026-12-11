import 'package:flutter/material.dart';

import '../../../core/data/repository.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/models/models.dart';
import '../../../core/state/app_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/evidence_photo_picker.dart';
import '../../../core/theme/app_icons.dart';

/// Citizen contribution: rating, review, visit date and an optional consented
/// photo. Everything goes to moderation; nothing is published directly.
class ContributeScreen extends StatefulWidget {
  const ContributeScreen({super.key, required this.venue});
  final Venue venue;

  @override
  State<ContributeScreen> createState() => _ContributeScreenState();
}

class _ContributeScreenState extends State<ContributeScreen> {
  final _text = TextEditingController();
  int _rating = 0;
  DateTime _visit = DateTime.now();
  EvidencePhoto? _photo;
  bool _tried = false;
  bool _sending = false;
  bool _failed = false;
  SubmissionReceipt? _receipt;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _valid =>
      _rating > 0 &&
      _text.text.trim().length >= 3 &&
      (_photo == null || _photo!.consent);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _visit,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
    );
    if (d != null) setState(() => _visit = d);
  }

  Future<void> _submit() async {
    setState(() => _tried = true);
    if (!_valid) return;
    setState(() {
      _sending = true;
      _failed = false;
    });
    try {
      final receipt = await AppScope.of(context).repository.submitReview(
            venueId: widget.venue.id,
            rating: _rating,
            text: _text.text.trim(),
            visitDate: _visit,
            photo: _photo,
          );
      if (mounted) setState(() => _receipt = receipt);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context).textTheme;

    if (_receipt != null)
      return _Pending(venue: widget.venue, receipt: _receipt!);

    return NqderPage(
      title: s.contributeTitle,
      bottom: FilledButton.icon(
        onPressed: _sending ? null : _submit,
        icon: _sending
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2.5, color: Colors.white))
            : const Icon(AppIcons.send),
        label: Text(_sending ? s.submitting : s.submitReview),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Text(widget.venue.name, style: t.headlineSmall),
          const SizedBox(height: 6),
          Text(s.contributeIntro, style: t.bodyLarge),
          const SizedBox(height: 24),
          SectionTitle(s.yourRating),
          _StarInput(
              value: _rating, onChanged: (v) => setState(() => _rating = v)),
          if (_tried && _rating == 0) _FieldError(s.ratingRequired),
          const SizedBox(height: 20),
          TextField(
            controller: _text,
            minLines: 4,
            maxLines: 8,
            maxLength: 1000,
            onChanged: (_) => setState(() {}),
            style: t.bodyLarge,
            decoration: InputDecoration(
              labelText: s.yourReview,
              hintText: s.yourReviewHint,
              hintMaxLines: 3,
              alignLabelWithHint: true,
              errorText: _tried && _text.text.trim().length < 3
                  ? s.reviewRequired
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            decoration: BoxDecoration(
              color: Tokens.surface,
              borderRadius: BorderRadius.circular(Tokens.radiusM),
              border: Border.all(color: Tokens.line, width: 1.5),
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
                        Text(s.visitDate, style: t.bodyMedium),
                        Text(formatDate(_visit, s.lang), style: t.titleMedium),
                      ],
                    ),
                  ),
                ),
                TextButton(onPressed: _pickDate, child: Text(s.changeDate)),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SectionTitle(s.photoOptional),
          EvidencePhotoPicker(
            showConsentError: _tried,
            onChanged: (p) => setState(() => _photo = p),
          ),
          if (_failed) ...[
            const SizedBox(height: 16),
            ErrorView(onRetry: _submit),
          ],
        ],
      ),
    );
  }
}

class _StarInput extends StatelessWidget {
  const _StarInput({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Row(
      children: [
        for (var i = 1; i <= 5; i++)
          Semantics(
            inMutuallyExclusiveGroup: true,
            selected: value == i,
            button: true,
            label: s.starLabel(i),
            child: ExcludeSemantics(
              child: IconButton(
                iconSize: 36,
                constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
                onPressed: () => onChanged(i),
                tooltip: s.starLabel(i),
                icon: Icon(
                  i <= value ? AppIcons.star : AppIcons.starOutline,
                  color: i <= value ? const Color(0xFFB07800) : Tokens.inkSoft,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FieldError extends StatelessWidget {
  const _FieldError(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(text,
              style: const TextStyle(color: Tokens.noFg, fontSize: 15)),
        ),
      );
}

class _Pending extends StatelessWidget {
  const _Pending({required this.venue, required this.receipt});
  final Venue venue;
  final SubmissionReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    return NqderPage(
      title: s.contributeTitle,
      leading: const SizedBox.shrink(),
      bottom: FilledButton(
        onPressed: () => Navigator.pop(context),
        child: Text(s.backToVenue),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        children: [
          Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                      color: Tokens.seaWash, shape: BoxShape.circle),
                  child: const Icon(AppIcons.mailSent,
                      size: 32, color: Tokens.sea),
                ),
                const SizedBox(height: 16),
                Text(s.pendingTitle, style: t.headlineSmall),
                const SizedBox(height: 8),
                Text(s.pendingBody, style: t.bodyLarge),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Tokens.surface,
              borderRadius: BorderRadius.circular(Tokens.radiusM),
              border: Border.all(color: Tokens.line, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(venue.name, style: t.titleMedium),
                const SizedBox(height: 8),
                StatusPill(
                  label: s.statusPending,
                  style: const StatusStyle(
                      Tokens.waitFg, Tokens.waitBg, AppIcons.pending),
                ),
                const SizedBox(height: 8),
                Text(formatDate(receipt.submittedAt, s.lang),
                    style: t.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
