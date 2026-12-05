// Bill Radar themes: 5 looks, each with its own colours and font.
// Everyone picks their own in the app (🎨). Only the look changes, never the data.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'logic.dart';

/// All colours a screen needs, read with `context.br`.
class BRColors extends ThemeExtension<BRColors> {
  const BRColors({
    required this.bg,
    required this.s,
    required this.c,
    required this.c2,
    required this.c3,
    required this.fg,
    required this.mut,
    required this.acc,
    required this.onAcc,
    required this.paid,
    required this.pend,
    required this.spent,
    required this.bad,
    required this.line,
    required this.line2,
    required this.goodBg,
    required this.badBg,
    required this.accBg,
    required this.warnBg,
    required this.hero,
    required this.heroBd,
    required this.hfg,
    required this.hmut,
    required this.nav,
    required this.pal,
    required this.light,
  });

  final Color bg, s, c, c2, c3, fg, mut, acc, onAcc, paid, pend, spent, bad, line, line2;
  final Color goodBg, badBg, accBg, warnBg, heroBd, hfg, hmut, nav;
  final Gradient hero;

  /// Section colours in this order: emi, bill, sub, rech, chit, ins.
  final List<Color> pal;
  final bool light;

  @override
  BRColors copyWith() => this;

  @override
  BRColors lerp(covariant ThemeExtension<BRColors>? other, double t) {
    if (other is! BRColors) return this;
    return t < 0.5 ? this : other;
  }
}

class BRTheme {
  const BRTheme(this.key, this.name, this.font, this.colors);
  final String key;
  final String name;
  final String font;
  final BRColors colors;
}

LinearGradient _g(Color a, Color b, [Color? c]) => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: c == null ? [a, b] : [a, b, c],
    );

const _midnightPal = [Color(0xFF8B8CFF), Color(0xFFF472B6), Color(0xFF22D3EE), Color(0xFFA3E635), Color(0xFFFBBF24), Color(0xFF5EC8C0)];

final themes = <BRTheme>[
  BRTheme(
    'midnight',
    'Midnight',
    'Inter',
    BRColors(
      bg: const Color(0xFF07090D),
      s: const Color(0xFF0D1117),
      c: const Color(0xFF161C26),
      c2: const Color(0xFF1C2430),
      c3: const Color(0xFF263041),
      fg: const Color(0xFFEEF2F8),
      mut: const Color(0xFF8B96A8),
      acc: const Color(0xFF7AA2FF),
      onAcc: const Color(0xFF0B1220),
      paid: const Color(0xFF34D399),
      pend: const Color(0xFFF5A524),
      spent: const Color(0xFFA78BFA),
      bad: const Color(0xFFFF7B7B),
      line: const Color(0xFF222B38),
      line2: const Color(0xFF3A4658),
      goodBg: const Color(0xFF13261F),
      badBg: const Color(0xFF2A1418),
      accBg: const Color(0xFF1B2A48),
      warnBg: const Color(0xFF2A1D10),
      hero: _g(const Color(0xFF1B2A48), const Color(0xFF141B27)),
      heroBd: const Color(0xFF2A3A5A),
      hfg: const Color(0xFFEEF2F8),
      hmut: const Color(0xFFB7C3D6),
      nav: const Color(0xFF111722),
      pal: _midnightPal,
      light: false,
    ),
  ),
  BRTheme(
    'onyx',
    'Onyx & Gold',
    'Manrope',
    BRColors(
      bg: const Color(0xFF050505),
      s: const Color(0xFF0B0B0C),
      c: const Color(0xFF151516),
      c2: const Color(0xFF1D1D1F),
      c3: const Color(0xFF2B2B2E),
      fg: const Color(0xFFF3EFE6),
      mut: const Color(0xFF8F8A80),
      acc: const Color(0xFFD4AF6A),
      onAcc: const Color(0xFF14110A),
      paid: const Color(0xFF8CC49A),
      pend: const Color(0xFFE3A564),
      spent: const Color(0xFFB49AD8),
      bad: const Color(0xFFE07A6E),
      line: const Color(0xFF232325),
      line2: const Color(0xFF3A3A3D),
      goodBg: const Color(0xFF16201A),
      badBg: const Color(0xFF241614),
      accBg: const Color(0xFF231E14),
      warnBg: const Color(0xFF261C12),
      hero: _g(const Color(0xFF262017), const Color(0xFF121110), const Color(0xFF0B0B0C)),
      heroBd: const Color(0xFF3A3223),
      hfg: const Color(0xFFF6F0E2),
      hmut: const Color(0xFFBCAE92),
      nav: const Color(0xFF0B0B0C),
      pal: const [Color(0xFFC9A96E), Color(0xFFD68C8C), Color(0xFF8FB8C9), Color(0xFFA9C48A), Color(0xFFB9A1D6), Color(0xFF8FC4B8)],
      light: false,
    ),
  ),
  BRTheme(
    'ocean',
    'Ocean Glass',
    'Plus Jakarta Sans',
    BRColors(
      bg: const Color(0xFF03141B),
      s: const Color(0xFF061D26),
      c: const Color(0xFF0B2A35),
      c2: const Color(0xFF103540),
      c3: const Color(0xFF1A4654),
      fg: const Color(0xFFE6F6F8),
      mut: const Color(0xFF86A9B2),
      acc: const Color(0xFF5EEAD4),
      onAcc: const Color(0xFF042A26),
      paid: const Color(0xFF4ADE80),
      pend: const Color(0xFFFBBF24),
      spent: const Color(0xFFC4A1FF),
      bad: const Color(0xFFFB7185),
      line: const Color(0xFF12343F),
      line2: const Color(0xFF24525F),
      goodBg: const Color(0xFF0C3326),
      badBg: const Color(0xFF3A1420),
      accBg: const Color(0xFF0E3A40),
      warnBg: const Color(0xFF33280C),
      hero: _g(const Color(0xFF0F5566), const Color(0xFF0A3341), const Color(0xFF072530)),
      heroBd: const Color(0xFF1F6474),
      hfg: const Color(0xFFF0FDFF),
      hmut: const Color(0xFFA5D4DC),
      nav: const Color(0xFF051A22),
      pal: const [Color(0xFF7DD3FC), Color(0xFFF9A8D4), Color(0xFF5EEAD4), Color(0xFFBEF264), Color(0xFFFCD34D), Color(0xFFA7F3D0)],
      light: false,
    ),
  ),
  BRTheme(
    'paper',
    'Paper Light',
    'DM Sans',
    BRColors(
      bg: const Color(0xFFE9E5DC),
      s: const Color(0xFFF7F5F0),
      c: const Color(0xFFFFFFFF),
      c2: const Color(0xFFF2EFE8),
      c3: const Color(0xFFE4DFD4),
      fg: const Color(0xFF1D1B18),
      mut: const Color(0xFF7A746A),
      acc: const Color(0xFF2F5BD3),
      onAcc: const Color(0xFFFFFFFF),
      paid: const Color(0xFF1F9D63),
      pend: const Color(0xFFC77D12),
      spent: const Color(0xFF7C5CD6),
      bad: const Color(0xFFD0453B),
      line: const Color(0xFFE6E1D6),
      line2: const Color(0xFFCFC8BA),
      goodBg: const Color(0xFFE3F4EA),
      badBg: const Color(0xFFFBE6E3),
      accBg: const Color(0xFFE6ECFB),
      warnBg: const Color(0xFFFBF0DD),
      hero: _g(const Color(0xFF24221E), const Color(0xFF3B362E)),
      heroBd: const Color(0xFF24221E),
      hfg: const Color(0xFFFAF7F0),
      hmut: const Color(0xFFCFC6B4),
      nav: const Color(0xFFFFFFFF),
      pal: const [Color(0xFF5B6EE1), Color(0xFFE0629A), Color(0xFF1AA3C4), Color(0xFF6AA832), Color(0xFFD99A1E), Color(0xFF2A9D8F)],
      light: true,
    ),
  ),
  BRTheme(
    'rose',
    'Rosé Plum',
    'Outfit',
    BRColors(
      bg: const Color(0xFF0C070E),
      s: const Color(0xFF140B17),
      c: const Color(0xFF1E1322),
      c2: const Color(0xFF28192D),
      c3: const Color(0xFF3A2741),
      fg: const Color(0xFFF8EEF5),
      mut: const Color(0xFFA893A6),
      acc: const Color(0xFFF0A6CA),
      onAcc: const Color(0xFF2A0F1E),
      paid: const Color(0xFF7DD3A8),
      pend: const Color(0xFFF6B26B),
      spent: const Color(0xFFB79CFF),
      bad: const Color(0xFFFF8A9A),
      line: const Color(0xFF2A1B2F),
      line2: const Color(0xFF4A3452),
      goodBg: const Color(0xFF14261F),
      badBg: const Color(0xFF33141F),
      accBg: const Color(0xFF3A1D30),
      warnBg: const Color(0xFF2E1D12),
      hero: _g(const Color(0xFF4A2246), const Color(0xFF26132A), const Color(0xFF160C19)),
      heroBd: const Color(0xFF5A2F55),
      hfg: const Color(0xFFFFF2F9),
      hmut: const Color(0xFFD9B5CC),
      nav: const Color(0xFF110A14),
      pal: const [Color(0xFFB79CFF), Color(0xFFF0A6CA), Color(0xFF7CC6E8), Color(0xFFB5E48C), Color(0xFFF6C76B), Color(0xFF9EE6D6)],
      light: false,
    ),
  ),
];

BRTheme themeOf(String key) => themes.firstWhere((t) => t.key == key, orElse: () => themes.first);

ThemeData buildTheme(String key) {
  final t = themeOf(key);
  final b = t.colors;
  final br = b.light ? Brightness.light : Brightness.dark;
  final cs = ColorScheme.fromSeed(seedColor: b.acc, brightness: br).copyWith(
    primary: b.acc,
    onPrimary: b.onAcc,
    secondary: b.acc,
    surface: b.s,
    onSurface: b.fg,
    onSurfaceVariant: b.mut,
    surfaceContainerLowest: b.bg,
    surfaceContainerLow: b.s,
    surfaceContainer: b.c,
    surfaceContainerHigh: b.c2,
    surfaceContainerHighest: b.c3,
    outline: b.line2,
    outlineVariant: b.line,
    error: b.bad,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: cs, brightness: br);
  // Each text style gets the theme's font (works with every google_fonts version).
  TextStyle? f(TextStyle? x) {
    if (x == null) return null;
    try {
      return GoogleFonts.getFont(t.font, textStyle: x);
    } catch (_) {
      return x;
    }
  }

  final bt = base.textTheme;
  var text = bt.copyWith(
    displayLarge: f(bt.displayLarge),
    displayMedium: f(bt.displayMedium),
    displaySmall: f(bt.displaySmall),
    headlineLarge: f(bt.headlineLarge),
    headlineMedium: f(bt.headlineMedium),
    headlineSmall: f(bt.headlineSmall),
    titleLarge: f(bt.titleLarge),
    titleMedium: f(bt.titleMedium),
    titleSmall: f(bt.titleSmall),
    bodyLarge: f(bt.bodyLarge),
    bodyMedium: f(bt.bodyMedium),
    bodySmall: f(bt.bodySmall),
    labelLarge: f(bt.labelLarge),
    labelMedium: f(bt.labelMedium),
    labelSmall: f(bt.labelSmall),
  );
  text = text.apply(bodyColor: b.fg, displayColor: b.fg);
  final radius = BorderRadius.circular(14);
  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: b.s,
    extensions: [b],
    cardTheme: CardThemeData(
      color: b.c,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: b.s,
      foregroundColor: b.fg,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: b.fg),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: b.nav,
      indicatorColor: b.acc.withValues(alpha: 0.18),
      surfaceTintColor: Colors.transparent,
      height: 68,
      iconTheme: WidgetStateProperty.resolveWith((st) => IconThemeData(color: st.contains(WidgetState.selected) ? b.acc : b.mut)),
      labelTextStyle: WidgetStateProperty.resolveWith((st) => TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: st.contains(WidgetState.selected) ? b.acc : b.mut,
          )),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: b.acc,
      foregroundColor: b.onAcc,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: b.acc,
        foregroundColor: b.onAcc,
        minimumSize: const Size(48, 48),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: b.fg,
        backgroundColor: b.c3,
        side: BorderSide.none,
        minimumSize: const Size(48, 48),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: b.acc)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: b.c2,
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: b.acc, width: 2)),
      labelStyle: TextStyle(color: b.mut),
      floatingLabelStyle: TextStyle(color: b.acc),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide(color: b.line),
      backgroundColor: b.c,
      selectedColor: b.acc,
      labelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: b.fg),
      secondaryLabelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: b.onAcc),
    ),
    dividerTheme: DividerThemeData(color: b.line, space: 1),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: b.s,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: b.line2,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    ),
    dialogTheme: DialogThemeData(backgroundColor: b.s, surfaceTintColor: Colors.transparent),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: b.fg,
      contentTextStyle: TextStyle(color: b.s, fontWeight: FontWeight.w700),
      actionTextColor: b.acc,
      shape: const StadiumBorder(),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? b.onAcc : b.mut),
      trackColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? b.acc : b.c3),
    ),
  );
}

extension BRContext on BuildContext {
  BRColors get br => Theme.of(this).extension<BRColors>()!;
}

/// Colour of a section (built-in ones follow the theme, your own keep their colour).
Color secColor(BuildContext context, String key) {
  final b = context.br;
  for (final x in sections) {
    if (x.key == key && x.color != null) return Color(x.color!);
  }
  const order = ['emi', 'bill', 'sub', 'rech', 'chit', 'ins'];
  final i = order.indexOf(key);
  return i >= 0 ? b.pal[i] : b.mut;
}

/// Colour picks for your own sections and banks.
const pickColors = [
  0xFFFB7185, 0xFF60A5FA, 0xFFF97316, 0xFF14B8A6, 0xFFE879F9, 0xFFFACC15, 0xFF94A3B8, 0xFF34D399, 0xFFA78BFA, 0xFFF5D547,
];
