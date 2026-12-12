import 'package:flutter/material.dart';

import '../models/models.dart';
import 'app_icons.dart';

/// Design tokens. One typeface (Readex Pro, built for reading ease, Latin and
/// Arabic). Colour never carries meaning alone: every status also has an
/// icon and words.
class Tokens {
  // Neutrals: white canvas, warm sand for tinted areas, green-black ink.
  static const ink = Color(0xFF17201E);
  static const inkSoft = Color(0xFF5C6966);
  static const paper = Color(0xFFFFFFFF);
  static const surface = Color(0xFFFFFFFF);
  static const sand = Color(0xFFF7F3EC);
  static const line = Color(0xFFEAE6DF);

  // Brand: deep teal from the logo, saffron for focus and small accents.
  static const sea = Color(0xFF0E5E52);
  static const seaDeep = Color(0xFF0A463D);
  static const seaWash = Color(0xFFE6F1EE);
  static const saffron = Color(0xFFF2B600);

  static const okFg = Color(0xFF1E7148);
  static const okBg = Color(0xFFE5F3EA);
  static const waitFg = Color(0xFF94580A);
  static const waitBg = Color(0xFFFCF0DC);
  static const noFg = Color(0xFFB42318);
  static const noBg = Color(0xFFFCE8E6);
  static const unkFg = Color(0xFF5C6966);
  static const unkBg = Color(0xFFF0EEEA);

  static const radiusL = 24.0;
  static const radiusM = 16.0;
  static const radiusS = 12.0;
  static const minTarget = 48.0;

  /// Two soft layers instead of an outline: depth without visual noise.
  static const shadow = [
    BoxShadow(color: Color(0x0F17201E), blurRadius: 16, offset: Offset(0, 4)),
    BoxShadow(color: Color(0x0A17201E), blurRadius: 3, offset: Offset(0, 1)),
  ];

  static BoxDecoration card({double radius = radiusL, Color color = surface}) =>
      BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: shadow);
}

/// Spacing scale. Use these instead of ad hoc numbers so rhythm stays even.
abstract final class Space {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;
}

class StatusStyle {
  const StatusStyle(this.fg, this.bg, this.icon);
  final Color fg;
  final Color bg;
  final IconData icon;

  static StatusStyle match(MatchState s) => switch (s) {
        MatchState.matches =>
          const StatusStyle(Tokens.okFg, Tokens.okBg, AppIcons.okFill),
        MatchState.needsConfirmation =>
          const StatusStyle(Tokens.waitFg, Tokens.waitBg, AppIcons.helpFill),
        MatchState.incompatible =>
          const StatusStyle(Tokens.noFg, Tokens.noBg, AppIcons.noFill),
      };

  static StatusStyle outcome(ReasonOutcome o) => switch (o) {
        ReasonOutcome.pass =>
          const StatusStyle(Tokens.okFg, Tokens.okBg, AppIcons.check),
        ReasonOutcome.fail =>
          const StatusStyle(Tokens.noFg, Tokens.noBg, AppIcons.close),
        ReasonOutcome.unknown =>
          const StatusStyle(Tokens.waitFg, Tokens.waitBg, AppIcons.unknown),
      };

  static StatusStyle evidence(EvidenceState s) => switch (s) {
        EvidenceState.verifiedAvailable =>
          const StatusStyle(Tokens.okFg, Tokens.okBg, AppIcons.verified),
        EvidenceState.verifiedUnavailable =>
          const StatusStyle(Tokens.noFg, Tokens.noBg, AppIcons.blocked),
        EvidenceState.conflicting =>
          const StatusStyle(Tokens.noFg, Tokens.noBg, AppIcons.conflict),
        EvidenceState.stale =>
          const StatusStyle(Tokens.waitFg, Tokens.waitBg, AppIcons.history),
        EvidenceState.userReported =>
          const StatusStyle(Tokens.waitFg, Tokens.waitBg, AppIcons.speech),
        EvidenceState.aiObserved =>
          const StatusStyle(Tokens.waitFg, Tokens.waitBg, AppIcons.aiFill),
        EvidenceState.notApplicable =>
          const StatusStyle(Tokens.unkFg, Tokens.unkBg, AppIcons.remove),
        EvidenceState.unknown =>
          const StatusStyle(Tokens.unkFg, Tokens.unkBg, AppIcons.help),
      };
}

ThemeData buildTheme() {
  const font = 'ReadexPro';
  final scheme = ColorScheme.fromSeed(
    seedColor: Tokens.sea,
    brightness: Brightness.light,
  ).copyWith(
    primary: Tokens.sea,
    onPrimary: Colors.white,
    surface: Tokens.surface,
    onSurface: Tokens.ink,
    onSurfaceVariant: Tokens.inkSoft,
    outline: Tokens.line,
    error: Tokens.noFg,
  );

  const text = TextTheme(
    displaySmall: TextStyle(
        fontSize: 30,
        height: 1.15,
        fontWeight: FontWeight.w700,
        color: Tokens.ink,
        letterSpacing: -0.4),
    headlineSmall: TextStyle(
        fontSize: 24,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: Tokens.ink),
    titleLarge: TextStyle(
        fontSize: 20,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: Tokens.ink),
    titleMedium: TextStyle(
        fontSize: 17,
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: Tokens.ink),
    bodyLarge: TextStyle(
        fontSize: 17,
        height: 1.5,
        fontWeight: FontWeight.w400,
        color: Tokens.ink),
    bodyMedium: TextStyle(
        fontSize: 15,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: Tokens.inkSoft),
    labelLarge:
        TextStyle(fontSize: 16, height: 1.2, fontWeight: FontWeight.w600),
    labelMedium:
        TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w500),
  );

  const focusSide = BorderSide(color: Tokens.saffron, width: 3);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: font,
    textTheme: text,
    scaffoldBackgroundColor: Tokens.paper,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    focusColor: Tokens.saffron.withAlpha(90),
    appBarTheme: const AppBarTheme(
      backgroundColor: Tokens.paper,
      foregroundColor: Tokens.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: Border(bottom: BorderSide(color: Colors.transparent)),
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontFamily: font,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Tokens.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 56),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        backgroundColor: Tokens.sea,
        foregroundColor: Colors.white,
        elevation: 0,
        textStyle: const TextStyle(
            fontFamily: font, fontSize: 17, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Tokens.radiusM)),
      ).copyWith(
        side: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.focused) ? focusSide : null),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        foregroundColor: Tokens.ink,
        side: const BorderSide(color: Tokens.ink, width: 1.2),
        textStyle: const TextStyle(
            fontFamily: font, fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Tokens.radiusM)),
      ).copyWith(
        side: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.focused)
                ? focusSide
                : const BorderSide(color: Tokens.ink, width: 1.2)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: Tokens.sea,
        textStyle: const TextStyle(
            fontFamily: font, fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Tokens.sand,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: const TextStyle(color: Tokens.inkSoft),
      floatingLabelStyle:
          const TextStyle(color: Tokens.sea, fontWeight: FontWeight.w600),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Tokens.radiusM),
          borderSide: const BorderSide(color: Tokens.line)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Tokens.radiusM),
          borderSide: const BorderSide(color: Colors.transparent)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Tokens.radiusM),
          borderSide: const BorderSide(color: Tokens.sea, width: 2.5)),
      errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Tokens.radiusM),
          borderSide: const BorderSide(color: Tokens.noFg, width: 1.5)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        textStyle: const WidgetStatePropertyAll(TextStyle(
            fontFamily: font, fontSize: 15, fontWeight: FontWeight.w600)),
        backgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Tokens.ink : Tokens.surface),
        foregroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.white : Tokens.ink),
        side: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.focused)
                ? focusSide
                : const BorderSide(color: Tokens.line, width: 1.2)),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      side: const BorderSide(color: Tokens.inkSoft, width: 2),
      fillColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? Tokens.sea : Colors.transparent),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: Tokens.surface,
      selectedColor: Tokens.ink,
      checkmarkColor: Colors.white,
      secondaryLabelStyle: TextStyle(
          fontFamily: font,
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: Colors.white),
      side: BorderSide(color: Tokens.line, width: 1.2),
      shape: StadiumBorder(),
      labelStyle: TextStyle(
          fontFamily: font,
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: Tokens.ink),
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Tokens.ink,
      contentTextStyle:
          TextStyle(fontFamily: font, fontSize: 16, color: Colors.white),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Tokens.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      indicatorColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontFamily: font,
            fontSize: 13,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color:
                s.contains(WidgetState.selected) ? Tokens.sea : Tokens.inkSoft,
          )),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            size: 26,
            color:
                s.contains(WidgetState.selected) ? Tokens.sea : Tokens.inkSoft,
          )),
    ),
    cardTheme: const CardThemeData(
        color: Tokens.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Tokens.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dividerTheme:
        const DividerThemeData(color: Tokens.line, thickness: 1, space: 1),
  );
}
