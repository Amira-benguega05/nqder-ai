import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/app_icons.dart';

/// Dates in the interface language. Algerian Arabic uses Latin digits.
String formatDate(DateTime d, String lang) {
  final locale = switch (lang) { 'ar' => 'ar_DZ', 'en' => 'en_GB', _ => 'fr' };
  final text = DateFormat.yMMMd(locale).format(d);
  // Algeria writes Arabic with Latin digits.
  const eastern = '٠١٢٣٤٥٦٧٨٩';
  return text.split('').map((c) {
    final i = eastern.indexOf(c);
    return i < 0 ? c : '$i';
  }).join();
}

/// Language switch, present in every app bar.
class LanguageMenu extends StatelessWidget {
  const LanguageMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    return PopupMenuButton<String>(
      tooltip: s.language,
      initialValue: s.lang,
      onSelected: scope.locale.set,
      itemBuilder: (_) => [
        for (final l in supportedLanguages)
          CheckedPopupMenuItem(
            value: l,
            checked: l == s.lang,
            child:
                Text(languageNames[l]!, style: const TextStyle(fontSize: 16)),
          ),
      ],
      child: Semantics(
        label: '${s.language}: ${languageNames[s.lang]}',
        child: ExcludeSemantics(
          child: Container(
            constraints: const BoxConstraints(
                minHeight: Tokens.minTarget, minWidth: Tokens.minTarget),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(AppIcons.translate, size: 22, color: Tokens.sea),
                const SizedBox(width: 6),
                Text(s.lang.toUpperCase(),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Tokens.sea,
                        fontSize: 15)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Standard page: app bar with language switch, readable max width.
class NqderPage extends StatelessWidget {
  const NqderPage({
    super.key,
    required this.title,
    required this.body,
    this.bottom,
    this.leading,
    this.large = false,
    this.actions = const [],
  });

  final String title;
  final Widget body;
  final Widget? bottom;
  final Widget? leading;

  /// Top-level pages: a big title under a quiet bar, like a section of
  /// the app rather than a step in a flow.
  final bool large;

  /// Extra app bar actions, shown before the language switch.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final content = large
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding:
                    const EdgeInsets.fromLTRB(Space.xxl, 0, Space.xxl, Space.s),
                child: Semantics(
                  header: true,
                  child: Text(title,
                      style: Theme.of(context).textTheme.displaySmall),
                ),
              ),
              Expanded(child: body),
            ],
          )
        : body;
    return Scaffold(
      appBar: AppBar(
        leading: leading,
        title: large ? null : Text(title),
        actions: [...actions, const LanguageMenu(), const SizedBox(width: 4)],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: content,
          ),
        ),
      ),
      bottomNavigationBar: bottom == null
          ? null
          : SafeArea(
              child: Align(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: SizedBox(width: double.infinity, child: bottom),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Status with icon and words, never colour alone.
class StatusPill extends StatelessWidget {
  const StatusPill(
      {super.key,
      required this.label,
      required this.style,
      this.large = false});
  final String label;
  final StatusStyle style;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: large ? 14 : 10, vertical: large ? 8 : 5),
      decoration: BoxDecoration(
        color: style.bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: large ? 22 : 18, color: style.fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: style.fg,
                fontWeight: FontWeight.w600,
                fontSize: large ? 16 : 14,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.label});
  final String? label;

  @override
  Widget build(BuildContext context) {
    final text = label ?? S.of(context).loading;
    return Semantics(
      liveRegion: true,
      label: text,
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(height: 16),
            ExcludeSemantics(
                child:
                    Text(text, style: Theme.of(context).textTheme.bodyLarge)),
          ],
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, this.message, required this.onRetry});
  final String? message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Tokens.noBg,
            borderRadius: BorderRadius.circular(Tokens.radiusM),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(AppIcons.offline, color: Tokens.noFg),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(message ?? s.errorGeneric,
                        style: Theme.of(context)
                            .textTheme
                            .bodyLarge
                            ?.copyWith(color: Tokens.noFg)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(AppIcons.refresh),
                label: Text(s.retry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Read-only star summary, read aloud as one sentence.
class RatingSummaryView extends StatelessWidget {
  const RatingSummaryView(
      {super.key, required this.rating, this.compact = false});
  final RatingSummary rating;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final mean = rating.mean.toStringAsFixed(1);
    final label = '${s.ratingOutOf(mean)}, ${s.reviewsCount(rating.count)}';
    if (rating.count == 0) {
      return Text(s.noReviews, style: Theme.of(context).textTheme.bodyMedium);
    }
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(AppIcons.star, color: Color(0xFFB07800), size: 20),
            const SizedBox(width: 4),
            Text(mean,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: compact ? 15 : 17,
                    color: Tokens.ink)),
            const SizedBox(width: 6),
            Text(s.reviewsCount(rating.count),
                style: TextStyle(
                    fontSize: compact ? 14 : 15, color: Tokens.inkSoft)),
          ],
        ),
      ),
    );
  }
}

/// Section heading used inside pages.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.subtitle});
  final String text;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text, style: t.titleLarge),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!, style: t.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small label showing that venue data is fictional (spec: label all synthetic data).
class FictionalTag extends StatelessWidget {
  const FictionalTag({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(AppIcons.demo, size: 16, color: Tokens.inkSoft),
        const SizedBox(width: 4),
        Flexible(
          child: Text(S.of(context).fictionalNotice,
              style: const TextStyle(fontSize: 13, color: Tokens.inkSoft)),
        ),
      ],
    );
  }
}
