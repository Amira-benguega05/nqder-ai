import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/data/repository.dart';
import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feature_icon.dart';
import '../../core/widgets/venue_photo.dart';

/// EF-06: the venue's demo profile, as it would be shared. Recognition is
/// scoped to the verified criteria, with the review date and expiry. It is
/// free: nothing here can be bought.
class VenueProfileScreen extends StatelessWidget {
  const VenueProfileScreen(
      {super.key, required this.venue, required this.recognition});
  final Venue venue;
  final Recognition recognition;

  String _shareText(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final criteria = recognition.criteria
        .map((c) => scope.registry.featureLabel(c.featureId, s.lang))
        .join(s.sep);
    return [
      venue.name,
      venue.address,
      s.recognitionText(formatDate(recognition.verifiedAt, s.lang), criteria,
          formatDate(recognition.expiresAt, s.lang)),
      s.notCertification,
      'Nqder AI',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = S.of(context);
    final t = Theme.of(context).textTheme;

    return NqderPage(
      title: s.profileTitle,
      bottom: FilledButton.icon(
        onPressed: () async {
          final messenger = ScaffoldMessenger.of(context);
          final copied = s.profileCopied;
          await Clipboard.setData(ClipboardData(text: _shareText(context)));
          messenger.showSnackBar(SnackBar(content: Text(copied)));
        },
        icon: const Icon(AppIcons.send),
        label: Text(s.shareProfile),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Space.xxl, Space.s, Space.xxl, Space.xxxl),
        children: [
          Container(
            decoration: Tokens.card(),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VenuePhoto(venueId: venue.id, radius: 0, aspectRatio: 16 / 9),
                Padding(
                  padding: const EdgeInsets.all(Space.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(venue.name, style: t.headlineSmall),
                      const SizedBox(height: 2),
                      Text(venue.address, style: t.bodyMedium),
                      if (venue.fictional) ...[
                        const SizedBox(height: Space.s),
                        const FictionalTag()
                      ],
                      const SizedBox(height: Space.xl),
                      Container(
                        padding: const EdgeInsets.all(Space.l),
                        decoration: BoxDecoration(
                            color: Tokens.okBg,
                            borderRadius:
                                BorderRadius.circular(Tokens.radiusM)),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(AppIcons.medalFill, color: Tokens.okFg),
                            const SizedBox(width: Space.m),
                            Expanded(
                              child: Text(
                                s.recognitionText(
                                  formatDate(recognition.verifiedAt, s.lang),
                                  recognition.criteria
                                      .map((c) => scope.registry
                                          .featureLabel(c.featureId, s.lang))
                                      .join(s.sep),
                                  formatDate(recognition.expiresAt, s.lang),
                                ),
                                style: t.bodyLarge
                                    ?.copyWith(fontSize: 16, color: Tokens.ink),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: Space.xl),
                      Text(s.verifiedCriteria, style: t.titleMedium),
                      const SizedBox(height: Space.s),
                      for (final c in recognition.criteria)
                        Padding(
                          padding:
                              const EdgeInsets.symmetric(vertical: Space.s),
                          child: MergeSemantics(
                            child: Row(
                              children: [
                                Icon(featureIcon(c.featureId),
                                    color: Tokens.ink, size: 22),
                                const SizedBox(width: Space.m),
                                Expanded(
                                  child: Text(
                                      scope.registry
                                          .featureLabel(c.featureId, s.lang),
                                      style: const TextStyle(
                                          fontSize: 16, color: Tokens.ink)),
                                ),
                                if (c.reviewedAt != null)
                                  Text(formatDate(c.reviewedAt!, s.lang),
                                      style: t.bodyMedium),
                                const SizedBox(width: Space.s),
                                const Icon(AppIcons.verified,
                                    color: Tokens.okFg, size: 20),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.l),
          Text(s.profileFree, style: t.bodyMedium),
          const SizedBox(height: Space.s),
          Text(s.notCertification, style: t.bodyMedium),
        ],
      ),
    );
  }
}
