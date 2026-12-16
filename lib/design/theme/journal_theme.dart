// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../components/crayon_border.dart';

class JournalColors {
  static const paper = Color(0xfffff8e7),
      ink = Color(0xff3c3530),
      brown = Color(0xff8b7666),
      rose = Color(0xffe98b8b),
      lavender = Color(0xffa99bd6),
      mint = Color(0xff9bc7b0),
      sun = Color(0xfff3c969),
      sky = Color(0xff9dc6d8);
}

const journalShape = CrayonBorder(
    radius: BorderRadius.only(
        topLeft: Radius.circular(20),
        topRight: Radius.circular(16),
        bottomLeft: Radius.circular(17),
        bottomRight: Radius.circular(22)));
ThemeData journalTheme(String name) {
  final dark = name == 'night';
  final accent = switch (name) {
    'blue' => JournalColors.sky,
    'rose' => JournalColors.rose,
    'sand' => JournalColors.sun,
    'night' => JournalColors.lavender,
    _ => JournalColors.mint
  };
  final paper = switch (name) {
    'blue' => const Color(0xffeaf4fb),
    'rose' => const Color(0xffffedef),
    'sand' => const Color(0xfffff0d5),
    'night' => const Color(0xff211e1c),
    _ => const Color(0xffeff7ee)
  };
  final cs = ColorScheme.fromSeed(
          seedColor: accent,
          brightness: dark ? Brightness.dark : Brightness.light)
      .copyWith(
          surface: dark
              ? const Color(0xff292522)
              : Color.lerp(paper, Colors.white, .5)!,
          onSurface: dark ? const Color(0xfffff1da) : JournalColors.ink,
          primary: dark
              ? accent
              : switch (name) {
                  'blue' => const Color(0xff436578),
                  'rose' => const Color(0xff895555),
                  'sand' => const Color(0xff775e2b),
                  _ => const Color(0xff49634f)
                },
          onPrimary: dark ? JournalColors.ink : Colors.white,
          primaryContainer: accent.withValues(alpha: dark ? .25 : .55),
          onPrimaryContainer: dark ? JournalColors.paper : JournalColors.ink,
          outline: dark ? const Color(0xffa39485) : JournalColors.brown,
          outlineVariant:
              dark ? const Color(0xff62574f) : const Color(0xffc4b4a0));
  final border = BorderSide(color: cs.outline, width: 2);
  return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      scaffoldBackgroundColor: paper,
      textTheme: TextTheme(
          headlineSmall:
              TextStyle(fontWeight: FontWeight.w800, color: cs.onSurface),
          titleLarge:
              TextStyle(fontWeight: FontWeight.w800, color: cs.onSurface)),
      cardTheme: CardThemeData(
          color: cs.surface,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: journalShape.copyWith(side: border)),
      dialogTheme: DialogThemeData(
          backgroundColor: cs.surface,
          shape: journalShape.copyWith(side: border)),
      navigationBarTheme: NavigationBarThemeData(
          backgroundColor: paper,
          indicatorColor: accent.withValues(alpha: .55),
          elevation: 0,
          labelTextStyle: WidgetStatePropertyAll(TextStyle(
              fontSize: 12, fontWeight: FontWeight.w700, color: cs.onSurface))),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              minimumSize: const Size(44, 48),
              shape: journalShape,
              side: BorderSide(color: cs.primary, width: 2),
              textStyle: const TextStyle(
                  fontFamily: 'Roboto', fontWeight: FontWeight.w800))),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
              minimumSize: const Size(44, 48),
              side: border,
              shape: journalShape,
              foregroundColor: cs.onSurface)),
      textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(minimumSize: const Size(44, 44))),
      iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(minimumSize: const Size(44, 44))),
      inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: cs.surface,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: CrayonInputBorder(
              borderRadius: BorderRadius.circular(16), borderSide: border),
          enabledBorder: CrayonInputBorder(
              borderRadius: BorderRadius.circular(16), borderSide: border),
          focusedBorder: CrayonInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: cs.primary, width: 3))),
      dividerTheme: DividerThemeData(color: cs.outlineVariant),
      progressIndicatorTheme: ProgressIndicatorThemeData(
          color: cs.primary,
          linearTrackColor: accent.withValues(alpha: .3),
          borderRadius: BorderRadius.circular(8)));
}
