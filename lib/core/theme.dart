import 'package:material_ui/material_ui.dart';

const paper = Color(0xFFF6F3EC);
const ink = Color(0xFF1A1D1A);
const forest = Color(0xFF1E3A34);
const orange = Color(0xFFD9532F);
const brick = Color(0xFFBA4122);
const muted = Color(0xFF626A64);
const emerald = Color(0xFF176847);
const straw = Color(0xFFFFBB66);
const rule = Color(0xFFE3E4DD);
const white = Colors.white;
const radius = BorderRadius.all(Radius.circular(15));
const titleFont = 'Space Grotesk';
const monoFont = 'JetBrains Mono';
const cardEdge = BorderSide(color: ink, width: 1.4);

TextStyle heading(double size, {Color? color}) => TextStyle(
  fontSize: size,
  fontFamily: titleFont,
  fontWeight: FontWeight.w700,
  letterSpacing: -size * .038,
  height: 1.16,
  color: color,
);
TextStyle label(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w600,
}) => TextStyle(
  fontFamily: 'DM Sans',
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: 1.32,
);
TextStyle mono(double size, {Color? color}) => TextStyle(
  fontSize: size,
  fontWeight: FontWeight.w500,
  fontFamily: monoFont,
  color: color,
  height: 1.35,
);

extension JournalColors on BuildContext {
  ColorScheme get palette => Theme.of(this).colorScheme;
  bool get dark => Theme.of(this).brightness == Brightness.dark;
  Color get fg => palette.onSurface;
  Color get card => palette.surface;
  Color get sub => palette.onSurfaceVariant;
  Color get accent => palette.primary;
  Color get signal => palette.secondary;
  Color get success => dark ? const Color(0xFF89E0BC) : emerald;
  Color get line => palette.outlineVariant;
  Color get soft => dark ? const Color(0xff2a3834) : const Color(0xfff3f4f0);
  Color get positiveBg =>
      dark ? const Color(0xff1e4236) : const Color(0xffe3f5eb);
  Color get selected => dark ? const Color(0xff326354) : forest;
  BoxDecoration surface({
    Color? color,
    double corner = 18,
    bool shadow = true,
    bool active = false,
  }) => BoxDecoration(
    color: color ?? card,
    borderRadius: BorderRadius.circular(corner),
    border: Border.all(
      color: active
          ? success
          : dark
          ? const Color(0xff43544d)
          : const Color(0xffd7dcd5),
      width: active ? 2 : 1.25,
    ),
    boxShadow: shadow
        ? [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.16 : .045),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.22 : .10),
              offset: const Offset(0, 1.75),
            ),
          ]
        : null,
  );
}

ThemeData journalTheme({bool dark = false}) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: forest,
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: dark ? const Color(0xFF9CDEC1) : forest,
        secondary: dark ? const Color(0xFFFF9878) : brick,
        surface: dark ? const Color(0xff1c2926) : white,
        onSurface: dark ? const Color(0xfff5f5ed) : ink,
        onSurfaceVariant: dark ? const Color(0xffb3c3bc) : muted,
        outlineVariant: dark ? const Color(0xff41514c) : rule,
      );
  final outline = OutlineInputBorder(
    borderSide: BorderSide(
      color: dark ? const Color(0xff657971) : const Color(0xffb1bcb6),
      width: 1.25,
    ),
    borderRadius: BorderRadius.circular(15),
  );
  return ThemeData(
    fontFamily: 'DM Sans',
    colorScheme: scheme,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    scaffoldBackgroundColor: dark ? const Color(0xff101917) : paper,
    dividerColor: scheme.outlineVariant,
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: scheme.primary,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: label(15),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xff15211e) : white,
      hintStyle: label(
        15,
        color: scheme.onSurfaceVariant,
        weight: FontWeight.w400,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 19, vertical: 18),
      border: outline,
      enabledBorder: outline,
      focusedBorder: outline.copyWith(
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: forest,
      actionTextColor: straw,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentTextStyle: label(14, color: white),
    ),
  );
}
