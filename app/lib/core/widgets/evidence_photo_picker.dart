import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/repository.dart';
import '../l10n/strings.dart';
import '../theme/app_theme.dart';

/// Shared upload component (M3 and M4): section, photo and explicit consent.
/// Reports the current photo through [onChanged]; null when there is none.
class EvidencePhotoPicker extends StatefulWidget {
  const EvidencePhotoPicker({
    super.key,
    required this.onChanged,
    this.showConsentError = false,
    this.initialSection = 'entrance',
    this.showSection = true,
    this.showConsent = true,
    this.externalConsent = false,
  });

  final ValueChanged<EvidencePhoto?> onChanged;
  final bool showConsentError;
  final String initialSection;

  /// Hide the section menu when the screen already asks for the section.
  final bool showSection;

  /// Hide the checkbox when the screen asks for one consent covering photo
  /// and text; [externalConsent] then carries that answer.
  final bool showConsent;
  final bool externalConsent;

  static const sections = ['entrance', 'interior', 'wc', 'parking', 'seating'];

  @override
  State<EvidencePhotoPicker> createState() => _EvidencePhotoPickerState();
}

class _EvidencePhotoPickerState extends State<EvidencePhotoPicker> {
  final _picker = ImagePicker();
  late String _section = widget.initialSection;
  XFile? _file;
  Uint8List? _bytes;
  bool _consent = false;

  Future<void> _pick(ImageSource source) async {
    final file = await _picker.pickImage(
        source: source, maxWidth: 1600, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() {
      _file = file;
      _bytes = bytes;
    });
    _emit();
  }

  void _emit() {
    if (_file == null) {
      widget.onChanged(null);
      return;
    }
    widget.onChanged(EvidencePhoto(
      bytes: _bytes!,
      fileName: _file!.name,
      section: widget.showSection ? _section : widget.initialSection,
      consent: widget.showConsent ? _consent : widget.externalConsent,
    ));
  }

  void _chooseSource() {
    final s = S.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(s.takePhoto),
              onTap: () {
                Navigator.pop(ctx);
                _pick(ImageSource.camera);
              },
            ),
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(s.chooseFromGallery),
              onTap: () {
                Navigator.pop(ctx);
                _pick(ImageSource.gallery);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(EvidencePhotoPicker old) {
    super.didUpdateWidget(old);
    if (old.externalConsent != widget.externalConsent ||
        old.initialSection != widget.initialSection) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _emit();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showSection)
          DropdownButtonFormField<String>(
            value: _section,
            decoration: InputDecoration(labelText: s.photoSection),
            items: [
              for (final sec in EvidencePhotoPicker.sections)
                DropdownMenuItem(value: sec, child: Text(s.section(sec))),
            ],
            onChanged: (v) {
              setState(() => _section = v ?? _section);
              _emit();
            },
          ),
        if (widget.showSection) const SizedBox(height: 12),
        if (_file == null)
          OutlinedButton.icon(
            onPressed: _chooseSource,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: Text(s.addPhoto),
          )
        else ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(Tokens.radiusM),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: Semantics(
                image: true,
                label: '${s.photoSection}: ${s.section(_section)}',
                child: Image.memory(_bytes!, fit: BoxFit.cover),
              ),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  _file = null;
                  _bytes = null;
                  _consent = false;
                });
                _emit();
              },
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text(s.removePhoto),
            ),
          ),
          if (widget.showConsent)
            Container(
              decoration: BoxDecoration(
                color: Tokens.surface,
                borderRadius: BorderRadius.circular(Tokens.radiusM),
                border: Border.all(
                  color: widget.showConsentError && !_consent
                      ? Tokens.noFg
                      : Tokens.line,
                  width: 1.5,
                ),
              ),
              child: CheckboxListTile(
                value: _consent,
                onChanged: (v) {
                  setState(() => _consent = v ?? false);
                  _emit();
                },
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(s.consentLabel, style: t.bodyLarge),
                subtitle: Text(s.consentHelp, style: t.bodyMedium),
              ),
            ),
          if (widget.showConsent && widget.showConsentError && !_consent)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(s.consentRequired,
                    style: const TextStyle(color: Tokens.noFg, fontSize: 15)),
              ),
            ),
        ],
      ],
    );
  }
}
