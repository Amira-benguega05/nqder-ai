import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_theme.dart';

/// Illustrations are drawn with five placeholder greys and painted with the
/// theme colours here, so a palette change never needs new artwork.
class _ThemeColors extends ColorMapper {
  const _ThemeColors();

  static const _map = <int, Color>{
    0xFFA1A1A1: Tokens.seaWash, // soft background shapes
    0xFFB2B2B2: Tokens.surface, // paper
    0xFFC3C3C3: Tokens.line, // outlines
    0xFFD4D4D4: Tokens.sea, // accent
    0xFFE5E5E5: Tokens.okFg, // success mark
  };

  @override
  Color substitute(
          String? id, String elementName, String attributeName, Color color) =>
      _map[color.toARGB32()] ?? color;
}

enum Illustration {
  emptyQueue('empty_queue'),
  noRecognition('no_recognition'),
  noResults('no_results');

  const Illustration(this.file);
  final String file;
}

/// Empty and "nothing yet" moments: a picture, one line saying what is
/// going on, one saying what to do, and at most one action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.illustration,
    required this.title,
    this.body,
    this.action,
    this.compact = false,
  });

  final Illustration illustration;
  final String title;
  final String? body;
  final Widget? action;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? Space.m : Space.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: SvgPicture.asset(
              'assets/illustrations/${illustration.file}.svg',
              height: compact ? 104 : 150,
              colorMapper: const _ThemeColors(),
            ),
          ),
          const SizedBox(height: Space.l),
          Text(title,
              style: compact ? t.titleMedium : t.titleLarge,
              textAlign: TextAlign.center),
          if (body != null) ...[
            const SizedBox(height: Space.s),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Text(body!,
                  style: t.bodyLarge?.copyWith(color: Tokens.inkSoft),
                  textAlign: TextAlign.center),
            ),
          ],
          if (action != null) ...[const SizedBox(height: Space.xl), action!],
        ],
      ),
    );
  }
}
