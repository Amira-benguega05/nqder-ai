import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/models/models.dart';
import '../../../core/state/app_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../search/search_screen.dart';
import '../../../core/theme/app_icons.dart';

/// S1: My access needs. Multiple essential and preferred needs, optional
/// numeric width, guest profile edited locally.
class NeedsScreen extends StatelessWidget {
  const NeedsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: scope.profile,
      builder: (context, _) {
        final profile = scope.profile;
        final e = profile.count(NeedLevel.essential);
        final p = profile.count(NeedLevel.preferred);
        return NqderPage(
          title: '',
          bottom: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(s.needsSummary(e, p),
                    textAlign: TextAlign.center, style: t.bodyMedium),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SearchScreen()),
                ),
                icon: const Icon(AppIcons.search),
                label: Text(s.findPlaces),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              _Hero(),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(s.needsTitle, style: t.headlineSmall),
                    ),
                  ),
                  if (e + p > 0)
                    TextButton(
                        onPressed: profile.clear, child: Text(s.resetNeeds)),
                ],
              ),
              const SizedBox(height: 6),
              Text(s.needsIntro, style: t.bodyLarge),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(AppIcons.lockOutline,
                      size: 18, color: Tokens.inkSoft),
                  const SizedBox(width: 6),
                  Expanded(child: Text(s.needsPrivacy, style: t.bodyMedium)),
                ],
              ),
              const SizedBox(height: 20),
              for (final f in scope.registry.features)
                if (f.id != 'stairs' && f.id != 'ramp')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _NeedCard(feature: f),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _Hero extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: Tokens.seaDeep,
        borderRadius: BorderRadius.circular(Tokens.radiusL),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                    color: Tokens.saffron, shape: BoxShape.circle),
                child:
                    const Icon(AppIcons.door, color: Tokens.seaDeep, size: 24),
              ),
              const SizedBox(width: 12),
              Text('Nqder AI',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(color: Colors.white)),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            s.tagline,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(color: Colors.white, fontSize: 28),
          ),
        ],
      ),
    );
  }
}

class _NeedCard extends StatefulWidget {
  const _NeedCard({required this.feature});
  final FeatureDef feature;

  @override
  State<_NeedCard> createState() => _NeedCardState();
}

class _NeedCardState extends State<_NeedCard> {
  final _width = TextEditingController();
  String? _widthError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final need = AppScope.of(context).profile.needFor(widget.feature.id);
    final text = need.minValue?.toString() ?? '';
    if (_width.text != text && _widthError == null) _width.text = text;
  }

  @override
  void dispose() {
    _width.dispose();
    super.dispose();
  }

  void _onWidth(String v) {
    final profile = AppScope.of(context).profile;
    final s = S.of(context);
    if (v.isEmpty) {
      setState(() => _widthError = null);
      profile.setMinValue(widget.feature.id, null);
      return;
    }
    final n = int.tryParse(v);
    if (n == null || n < 50 || n > 150) {
      setState(() => _widthError = s.minWidthInvalid);
      return;
    }
    setState(() => _widthError = null);
    profile.setMinValue(widget.feature.id, n);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final f = widget.feature;
    final need = scope.profile.needFor(f.id);
    final selected = need.level != NeedLevel.none;
    final levels = f.preferenceOnly
        ? const [NeedLevel.none, NeedLevel.preferred]
        : NeedLevel.values;

    String levelLabel(NeedLevel l) => switch (l) {
          NeedLevel.none => s.levelNone,
          NeedLevel.preferred => s.levelPreferred,
          NeedLevel.essential => s.levelEssential,
        };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.radiusM),
        border: Border.all(
          color: need.level == NeedLevel.essential
              ? Tokens.sea
              : selected
                  ? Tokens.sea.withAlpha(110)
                  : Tokens.line,
          width: need.level == NeedLevel.essential ? 2 : 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(pickLang(f.labels, s.lang), style: t.titleMedium),
          ),
          const SizedBox(height: 4),
          Text(pickLang(f.hints, s.lang), style: t.bodyMedium),
          if (f.preferenceOnly) ...[
            const SizedBox(height: 6),
            Text(s.quietPreferenceOnly,
                style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
          ],
          const SizedBox(height: 12),
          _LevelSelector(
            levels: levels,
            value: need.level,
            label: levelLabel,
            groupLabel: pickLang(f.labels, s.lang),
            onChanged: (l) {
              scope.profile.setLevel(f.id, l);
              if (l != NeedLevel.essential) {
                _width.clear();
                setState(() => _widthError = null);
              }
            },
          ),
          if (f.id == 'door_clearance' &&
              need.level == NeedLevel.essential) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _width,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3)
              ],
              onChanged: _onWidth,
              decoration: InputDecoration(
                labelText: s.minWidthLabel,
                helperText: s.minWidthHelp,
                helperMaxLines: 2,
                errorText: _widthError,
                suffixText: 'cm',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Three-way choice (not needed, preferred, essential) as one segmented row.
/// Labels wrap instead of truncating at large text sizes.
class _LevelSelector extends StatelessWidget {
  const _LevelSelector({
    required this.levels,
    required this.value,
    required this.label,
    required this.groupLabel,
    required this.onChanged,
  });

  final List<NeedLevel> levels;
  final NeedLevel value;
  final String Function(NeedLevel) label;
  final String groupLabel;
  final ValueChanged<NeedLevel> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Tokens.paper,
        borderRadius: BorderRadius.circular(Tokens.radiusM),
        border: Border.all(color: Tokens.line, width: 1.5),
      ),
      padding: const EdgeInsets.all(4),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final l in levels) Expanded(child: _segment(context, l)),
          ],
        ),
      ),
    );
  }

  Widget _segment(BuildContext context, NeedLevel l) {
    final selected = value == l;
    final Color bg;
    final Color fg;
    if (!selected) {
      bg = Colors.transparent;
      fg = Tokens.inkSoft;
    } else if (l == NeedLevel.essential) {
      bg = Tokens.sea;
      fg = Colors.white;
    } else if (l == NeedLevel.preferred) {
      bg = Tokens.seaWash;
      fg = Tokens.seaDeep;
    } else {
      bg = Tokens.surface;
      fg = Tokens.ink;
    }
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      button: true,
      label: '${label(l)}, $groupLabel',
      child: ExcludeSemantics(
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(Tokens.radiusS),
          elevation: selected && l == NeedLevel.none ? 1 : 0,
          child: InkWell(
            borderRadius: BorderRadius.circular(Tokens.radiusS),
            onTap: () => onChanged(l),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Tokens.minTarget),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (selected && l != NeedLevel.none) ...[
                      Icon(AppIcons.check, size: 18, color: fg),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        label(l),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: fg,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 15,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
