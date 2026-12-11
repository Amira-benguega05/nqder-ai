import 'package:flutter/material.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/models/models.dart';
import '../../../core/state/app_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import 'results_screen.dart';
import '../../../core/theme/app_icons.dart';

/// S2: search. Natural language is a convenience, not a gate: the same
/// editable filters work without it, and profile essentials are locked in.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _query = TextEditingController();
  late SearchDraft _draft;
  bool _parsing = false;
  bool _parsedByAi = false;
  bool _parseFailed = false;
  bool _initialised = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    final profile = AppScope.of(context).profile.needs;
    _draft = SearchDraft(
      essential: profile.where((n) => n.level == NeedLevel.essential).toList(),
      preferred: profile.where((n) => n.level == NeedLevel.preferred).toList(),
    );
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Set<String> get _lockedIds => {
        for (final n in AppScope.of(context).profile.needs)
          if (n.level == NeedLevel.essential) n.featureId,
      };

  Future<void> _parse() async {
    final text = _query.text.trim();
    if (text.isEmpty) return;
    FocusScope.of(context).unfocus();
    final scope = AppScope.of(context);
    setState(() {
      _parsing = true;
      _parseFailed = false;
    });
    try {
      final draft =
          await scope.repository.parseSearch(text, scope.profile.needs);
      if (!mounted) return;
      setState(() {
        _draft = draft;
        _parsedByAi = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _parseFailed = true);
    } finally {
      if (mounted) setState(() => _parsing = false);
    }
  }

  void _removeNeed(Need n, {required bool essential}) {
    setState(() {
      _draft = essential
          ? _draft.copyWith(essential: [..._draft.essential]..remove(n))
          : _draft.copyWith(preferred: [..._draft.preferred]..remove(n));
    });
  }

  void _addNeed(String featureId, {required bool essential}) {
    final need = Need(
      featureId: featureId,
      level: essential ? NeedLevel.essential : NeedLevel.preferred,
    );
    setState(() {
      _draft = essential
          ? _draft.copyWith(essential: [..._draft.essential, need])
          : _draft.copyWith(preferred: [..._draft.preferred, need]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final reg = scope.registry;

    return NqderPage(
      title: s.searchTitle,
      large: true,
      bottom: FilledButton.icon(
        onPressed: _parsing
            ? null
            : () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ResultsScreen(filters: _draft),
                )),
        icon: const Icon(AppIcons.search),
        label: Text(s.runSearch),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Space.xxl, Space.s, Space.xxl, Space.xxxl),
        children: [
          // 1. Say it in your own words (optional).
          Container(
            decoration: Tokens.card(),
            padding:
                const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, Space.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(AppIcons.ai, color: Tokens.sea, size: 20),
                    const SizedBox(width: Space.s),
                    Expanded(
                        child: Text(s.searchFieldLabel, style: t.titleMedium)),
                  ],
                ),
                const SizedBox(height: Space.m),
                TextField(
                  controller: _query,
                  minLines: 2,
                  maxLines: 4,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _parse(),
                  onChanged: (_) => setState(() {}),
                  style: t.bodyLarge,
                  decoration: InputDecoration(
                    hintText: s.searchHint,
                    hintMaxLines: 2,
                  ),
                ),
                const SizedBox(height: Space.m),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      backgroundColor: Tokens.ink,
                      padding: const EdgeInsets.symmetric(
                          horizontal: Space.l, vertical: Space.m),
                    ),
                    onPressed:
                        _parsing || _query.text.trim().isEmpty ? null : _parse,
                    icon: _parsing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.5, color: Colors.white))
                        : const Icon(AppIcons.ai, size: 18),
                    label: Text(_parsing ? s.understanding : s.understand),
                  ),
                ),
              ],
            ),
          ),
          if (_parseFailed) ...[
            const SizedBox(height: Space.m),
            _Notice(
                icon: AppIcons.info,
                fg: Tokens.waitFg,
                bg: Tokens.waitBg,
                text: s.parserFailed),
          ],
          if (_parsedByAi) ...[
            const SizedBox(height: Space.m),
            _Notice(
                icon: AppIcons.check,
                fg: Tokens.seaDeep,
                bg: Tokens.seaWash,
                text: s.draftIntro),
          ],
          const SizedBox(height: Space.xxxl),

          // 2. The filters themselves: always editable, AI or not.
          Semantics(
              header: true, child: Text(s.draftTitle, style: t.titleLarge)),
          const SizedBox(height: Space.l),
          _ChoiceRow(
            label: s.category,
            anyLabel: s.anyCategory,
            value: _draft.category,
            options: {
              for (final c in reg.categories) c.id: pickLang(c.labels, s.lang)
            },
            onChanged: (v) => setState(() => _draft =
                _draft.copyWith(category: v, clearCategory: v == null)),
          ),
          const SizedBox(height: Space.xl),
          _ChoiceRow(
            label: s.area,
            anyLabel: s.anyArea,
            value: _draft.areaId,
            options: {
              for (final a in reg.areas) a.id: pickLang(a.labels, s.lang)
            },
            onChanged: (v) => setState(() =>
                _draft = _draft.copyWith(areaId: v, clearArea: v == null)),
          ),
          const SizedBox(height: Space.xxl),
          _NeedGroup(
            title: s.essentialNeeds,
            needs: _draft.essential,
            locked: _lockedIds,
            onRemove: (n) => _removeNeed(n, essential: true),
            addable: [
              for (final f in reg.features)
                if (!f.preferenceOnly &&
                    f.id != 'stairs' &&
                    f.id != 'ramp' &&
                    _draft.essential.every((n) => n.featureId != f.id) &&
                    _draft.preferred.every((n) => n.featureId != f.id))
                  f,
            ],
            onAdd: (id) => _addNeed(id, essential: true),
          ),
          const SizedBox(height: Space.xl),
          _NeedGroup(
            title: s.preferredNeeds,
            needs: _draft.preferred,
            locked: const {},
            onRemove: (n) => _removeNeed(n, essential: false),
            addable: [
              for (final f in reg.features)
                if (f.id != 'stairs' &&
                    f.id != 'ramp' &&
                    _draft.essential.every((n) => n.featureId != f.id) &&
                    _draft.preferred.every((n) => n.featureId != f.id))
                  f,
            ],
            onAdd: (id) => _addNeed(id, essential: false),
          ),
          if (_draft.unresolved.isNotEmpty) ...[
            const SizedBox(height: Space.xxl),
            _UnresolvedCard(terms: _draft.unresolved),
          ],
        ],
      ),
    );
  }
}

/// A small set of options as chips: faster to scan than a dropdown.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.anyLabel,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String anyLabel;
  final String? value;
  final Map<String, String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget chip(String? id, String text) {
      final selected = value == id;
      return ChoiceChip(
        label: Text(text),
        selected: selected,
        showCheckmark: false,
        labelStyle: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: selected ? Colors.white : Tokens.ink,
        ),
        onSelected: (_) => onChanged(id),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.labelMedium?.copyWith(color: Tokens.inkSoft)),
        const SizedBox(height: Space.s),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            chip(null, anyLabel),
            for (final e in options.entries) chip(e.key, e.value),
          ],
        ),
      ],
    );
  }
}

class _NeedGroup extends StatelessWidget {
  const _NeedGroup({
    required this.title,
    required this.needs,
    required this.locked,
    required this.onRemove,
    required this.addable,
    required this.onAdd,
  });

  final String title;
  final List<Need> needs;
  final Set<String> locked;
  final ValueChanged<Need> onRemove;
  final List<FeatureDef> addable;
  final ValueChanged<String> onAdd;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;

    String label(Need n) {
      final base = scope.registry.featureLabel(n.featureId, s.lang);
      return n.minValue == null ? base : '$base ≥ ${n.minValue} cm';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
            header: true,
            child: Text(title,
                style: t.labelMedium?.copyWith(color: Tokens.inkSoft))),
        const SizedBox(height: Space.s),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (needs.isEmpty) Text(s.noneSelected, style: t.bodyMedium),
            for (final n in needs)
              if (locked.contains(n.featureId))
                Tooltip(
                  message: s.fromProfileLocked,
                  child: Semantics(
                    label: '${label(n)}, ${s.fromProfile}',
                    hint: s.fromProfileLocked,
                    child: ExcludeSemantics(
                      child: Chip(
                        avatar: const Icon(AppIcons.lock,
                            size: 18, color: Tokens.sea),
                        label: Text(label(n),
                            style: const TextStyle(
                                color: Tokens.seaDeep,
                                fontWeight: FontWeight.w600)),
                        backgroundColor: Tokens.seaWash,
                        side: BorderSide.none,
                      ),
                    ),
                  ),
                )
              else
                InputChip(
                  label: Text(label(n)),
                  onDeleted: () => onRemove(n),
                  deleteButtonTooltipMessage: '${s.removeNeed}: ${label(n)}',
                  deleteIcon: const Icon(AppIcons.close, size: 20),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                ),
            if (addable.isNotEmpty)
              PopupMenuButton<String>(
                tooltip: '${s.addNeed}: $title',
                onSelected: onAdd,
                itemBuilder: (_) => [
                  for (final f in addable)
                    PopupMenuItem(
                        value: f.id, child: Text(pickLang(f.labels, s.lang))),
                ],
                child: Container(
                  constraints:
                      const BoxConstraints(minHeight: Tokens.minTarget),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(AppIcons.add, color: Tokens.sea),
                      const SizedBox(width: 4),
                      Text(s.addNeed,
                          style: const TextStyle(
                              color: Tokens.sea,
                              fontWeight: FontWeight.w600,
                              fontSize: 15)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _UnresolvedCard extends StatelessWidget {
  const _UnresolvedCard({required this.terms});
  final List<String> terms;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Tokens.sand,
        borderRadius: BorderRadius.circular(Tokens.radiusL),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(AppIcons.text, color: Tokens.unkFg),
              const SizedBox(width: 8),
              Expanded(child: Text(s.unresolvedTitle, style: t.titleMedium)),
            ],
          ),
          const SizedBox(height: 6),
          Text(s.unresolvedBody, style: t.bodyMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final term in terms)
                Chip(
                  label: Text('“$term”'),
                  backgroundColor: Tokens.surface,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(
      {required this.icon,
      required this.fg,
      required this.bg,
      required this.text});
  final IconData icon;
  final Color fg;
  final Color bg;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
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
                    style: TextStyle(color: fg, fontSize: 16, height: 1.4))),
          ],
        ),
      ),
    );
  }
}
