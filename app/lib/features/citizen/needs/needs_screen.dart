import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/models/models.dart';
import '../../../core/state/app_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../search/search_screen.dart';
import '../search/results_screen.dart';
import '../../../core/widgets/venue_photo.dart';
import '../../../core/theme/app_icons.dart';

/// Citizen home (S1). Breathing room first: who we are, one search entry,
/// the person's needs as a short list (edited in a sheet), then places.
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
        final features = [
          for (final f in scope.registry.features)
            if (f.id != 'stairs' && f.id != 'ramp') f
        ];
        return Scaffold(
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                      Space.xxl, Space.m, Space.xxl, Space.xxxl),
                  children: [
                    const Row(
                      children: [NqderLogo(size: 30), Spacer(), LanguageMenu()],
                    ),
                    const SizedBox(height: Space.xxxl),
                    Semantics(
                        header: true,
                        child: Text(s.tagline, style: t.displaySmall)),
                    const SizedBox(height: Space.s),
                    Text(s.homeSub,
                        style: t.bodyLarge?.copyWith(color: Tokens.inkSoft)),
                    const SizedBox(height: Space.xxl),
                    _SearchPill(label: s.findPlaces),
                    const SizedBox(height: 40),
                    Semantics(
                        header: true,
                        child: Text(s.placesTitle, style: t.titleLarge)),
                    const SizedBox(height: Space.xs),
                    Text(s.placesSub, style: t.bodyMedium),
                    const SizedBox(height: Space.l),
                    _PlacesCarousel(
                      needsKey: [
                        for (final n in profile.needs)
                          '${n.featureId}:${n.level.name}:${n.minValue}'
                      ].join('|'),
                    ),
                    const SizedBox(height: 40),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(s.needsTitle, style: t.titleLarge),
                          ),
                        ),
                        if (e + p > 0)
                          TextButton(
                              onPressed: profile.clear,
                              child: Text(s.resetNeeds)),
                      ],
                    ),
                    const SizedBox(height: Space.xs),
                    Row(
                      children: [
                        const Icon(AppIcons.lockOutline,
                            size: 16, color: Tokens.inkSoft),
                        const SizedBox(width: 6),
                        Expanded(
                            child: Text(s.needsPrivacy, style: t.bodyMedium)),
                      ],
                    ),
                    const SizedBox(height: Space.l),
                    Container(
                      decoration: Tokens.card(),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (var i = 0; i < features.length; i++) ...[
                            if (i > 0) const Divider(indent: 72),
                            _NeedRow(feature: features[i]),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: Space.s),
                    Semantics(
                      liveRegion: true,
                      child: Text(s.needsSummary(e, p), style: t.bodyMedium),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

IconData featureIcon(String id) => switch (id) {
      'step_free_entrance' => AppIcons.wheelchair,
      'stairs' => AppIcons.steps,
      'ramp' => AppIcons.ramp,
      'door_clearance' => AppIcons.door,
      'accessible_wc' => AppIcons.toilet,
      'interior_circulation' => AppIcons.path,
      'accessible_parking' => AppIcons.parking,
      'accessible_seating' => AppIcons.seat,
      'quiet_hours' => AppIcons.quiet,
      _ => AppIcons.info,
    };

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x1A17201E),
                  blurRadius: 20,
                  offset: Offset(0, 6)),
              BoxShadow(
                  color: Color(0x0D17201E),
                  blurRadius: 2,
                  offset: Offset(0, 1)),
            ],
            color: Tokens.surface,
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SearchScreen()),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  Space.xl, Space.l, Space.s, Space.l),
              child: Row(
                children: [
                  const Icon(AppIcons.search, color: Tokens.ink),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Text(label,
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: Tokens.ink)),
                  ),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                        color: Tokens.sea, shape: BoxShape.circle),
                    child: const Icon(AppIcons.next,
                        color: Colors.white, size: 18),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One need as a list row: icon, name, current level. Tap to change.
class _NeedRow extends StatelessWidget {
  const _NeedRow({required this.feature});
  final FeatureDef feature;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final need = scope.profile.needFor(feature.id);
    final (label, color, bg) = switch (need.level) {
      NeedLevel.essential => (s.levelEssential, Colors.white, Tokens.sea),
      NeedLevel.preferred => (s.levelPreferred, Tokens.seaDeep, Tokens.seaWash),
      NeedLevel.none => (s.levelNone, Tokens.inkSoft, Tokens.sand),
    };
    final name = pickLang(feature.labels, s.lang);
    final extra = feature.id == 'door_clearance' && need.minValue != null
        ? ' (${need.minValue} cm)'
        : '';
    return Semantics(
      button: true,
      label: '$name, $label$extra',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => Padding(
            padding: EdgeInsets.fromLTRB(Space.xxl, 0, Space.xxl,
                Space.xxl + MediaQuery.of(context).viewInsets.bottom),
            child: _NeedCard(feature: feature),
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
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
                  child: Icon(featureIcon(feature.id),
                      color: Tokens.ink, size: 22),
                ),
                const SizedBox(width: Space.l),
                Expanded(
                  child: Text(name + extra,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Tokens.ink,
                          height: 1.3)),
                ),
                if (need.level != NeedLevel.none) ...[
                  const SizedBox(width: Space.s),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                        color: bg, borderRadius: BorderRadius.circular(999)),
                    child: Text(label,
                        style: TextStyle(
                            color: color,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ),
                ],
                const SizedBox(width: Space.xs),
                const Icon(AppIcons.next, size: 18, color: Tokens.inkSoft),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Places with the person's current needs applied, photo first.
class _PlacesCarousel extends StatefulWidget {
  const _PlacesCarousel({required this.needsKey});
  final String needsKey;

  @override
  State<_PlacesCarousel> createState() => _PlacesCarouselState();
}

class _PlacesCarouselState extends State<_PlacesCarousel> {
  Future<List<VenueMatch>>? _future;
  String _key = '';
  SearchDraft _draft = const SearchDraft();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant _PlacesCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _refresh();
  }

  void _refresh() {
    final scope = AppScope.of(context);
    final needs = scope.profile.needs;
    final key = needs
        .map((n) => '${n.featureId}:${n.level.name}:${n.minValue}')
        .join('|');
    if (_future != null && key == _key) return;
    _key = key;
    _draft = SearchDraft(
      essential: needs.where((n) => n.level == NeedLevel.essential).toList(),
      preferred: needs.where((n) => n.level == NeedLevel.preferred).toList(),
    );
    _future = scope.repository.findMatches(_draft);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 286,
      child: FutureBuilder<List<VenueMatch>>(
        future: _future,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: LoadingView());
          final all = snap.data!;
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: all.length,
            separatorBuilder: (_, __) => const SizedBox(width: Space.l),
            itemBuilder: (context, i) => SizedBox(
              width: 236,
              child: VenueTile(
                  match: all[i],
                  filters: _draft,
                  showVerdict: _draft.essential.isNotEmpty ||
                      _draft.preferred.isNotEmpty),
            ),
          );
        },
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
    final levels = f.preferenceOnly
        ? const [NeedLevel.none, NeedLevel.preferred]
        : NeedLevel.values;

    String levelLabel(NeedLevel l) => switch (l) {
          NeedLevel.none => s.levelNone,
          NeedLevel.preferred => s.levelPreferred,
          NeedLevel.essential => s.levelEssential,
        };

    return ListenableBuilder(
      listenable: scope.profile,
      builder: (context, _) {
        final need = scope.profile.needFor(f.id);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(featureIcon(f.id), size: 28, color: Tokens.sea),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(pickLang(f.labels, s.lang),
                        style: t.headlineSmall),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(pickLang(f.hints, s.lang), style: t.bodyMedium),
            if (f.preferenceOnly) ...[
              const SizedBox(height: 6),
              Text(s.quietPreferenceOnly,
                  style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
            ],
            const SizedBox(height: Space.xl),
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
            const SizedBox(height: Space.xxl),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(s.done),
              ),
            ),
          ],
        );
      },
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
        boxShadow: Tokens.shadow,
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
