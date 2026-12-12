import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_theme.dart';

/// Venue photos are plain files named after the venue id:
///   assets/photos/ven_cafe_atlas_1.jpg, ven_cafe_atlas_2.jpg ...
/// Real, consented photos go in assets/photos/. assets/photos/preview/ holds
/// stand-ins for design checks only; it is git-ignored and real photos
/// always win. Dropping files in is enough, no code change.
class VenuePhotos {
  VenuePhotos._();
  static Future<Map<String, List<String>>>? _index;

  static Future<Map<String, List<String>>> _load() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final real = <String, List<String>>{};
    final preview = <String, List<String>>{};
    final re = RegExp(
        r'^assets/photos/(preview/)?(ven_[a-z0-9_]+?)_(\d+)\.(jpe?g|png|webp)$');
    for (final a in manifest.listAssets()..sort()) {
      final m = re.firstMatch(a);
      if (m == null) continue;
      (m.group(1) == null ? real : preview)
          .putIfAbsent(m.group(2)!, () => [])
          .add(a);
    }
    return {...preview, ...real};
  }

  static Future<List<String>> of(String venueId) async =>
      (await (_index ??= _load()))[venueId] ?? const [];
}

/// A venue photo, or a calm branded placeholder when there is none yet.
class VenuePhoto extends StatelessWidget {
  const VenuePhoto(
      {super.key,
      required this.venueId,
      this.index = 0,
      this.radius = Tokens.radiusL,
      this.aspectRatio});
  final String venueId;
  final int index;
  final double radius;
  final double? aspectRatio;

  @override
  Widget build(BuildContext context) {
    final child = FutureBuilder<List<String>>(
      future: VenuePhotos.of(venueId),
      builder: (context, snap) {
        final list = snap.data ?? const [];
        if (snap.connectionState != ConnectionState.done)
          return const ColoredBox(color: Tokens.sand);
        if (list.length <= index) return const PhotoPlaceholder();
        return Image.asset(list[index],
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const PhotoPlaceholder());
      },
    );
    final clipped = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox.expand(child: child));
    return aspectRatio == null
        ? clipped
        : AspectRatio(aspectRatio: aspectRatio!, child: clipped);
  }
}

class PhotoPlaceholder extends StatelessWidget {
  const PhotoPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Tokens.sand,
      child: Center(
        child: Opacity(
          opacity: 0.35,
          child: SvgPicture.asset('assets/brand/pin.svg', height: 56),
        ),
      ),
    );
  }
}

/// Logo: pin mark plus the name.
class NqderLogo extends StatelessWidget {
  const NqderLogo({super.key, this.size = 32, this.light = false});
  final double size;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Nqder AI',
      excludeSemantics: true,
      // The wordmark is Latin: it never mirrors, even in Arabic.
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset('assets/brand/pin.svg', height: size),
            SizedBox(width: size * 0.28),
            Text('nqder',
                style: TextStyle(
                  fontSize: size * 0.82,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.5,
                  color: light ? Colors.white : Tokens.sea,
                  height: 1,
                )),
            const SizedBox(width: 4),
            Container(
              padding: EdgeInsets.symmetric(
                  horizontal: size * 0.16, vertical: size * 0.06),
              decoration: BoxDecoration(
                color: light ? Tokens.saffron : Tokens.seaWash,
                borderRadius: BorderRadius.circular(size * 0.18),
              ),
              child: Text('AI',
                  style: TextStyle(
                    fontSize: size * 0.36,
                    fontWeight: FontWeight.w600,
                    color: light ? Tokens.seaDeep : Tokens.sea,
                    height: 1.1,
                  )),
            ),
          ],
        ),
      ),
    );
  }
}
