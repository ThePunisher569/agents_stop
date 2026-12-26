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

TextStyle heading(double size, {Color color = ink}) => TextStyle(
  fontSize: size,
  fontFamily: titleFont,
  fontWeight: FontWeight.w700,
  letterSpacing: -size * .038,
  height: 1.16,
  color: color,
);
TextStyle label(
  double size, {
  Color color = ink,
  FontWeight weight = FontWeight.w600,
}) => TextStyle(
  fontFamily: 'DM Sans',
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: 1.32,
);
TextStyle mono(double size, {Color color = muted}) => TextStyle(
  fontSize: size,
  fontWeight: FontWeight.w500,
  fontFamily: monoFont,
  color: color,
  height: 1.35,
);
BoxDecoration surface({
  Color color = white,
  double corner = 15,
  bool shadow = true,
}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(corner),
  border: Border.all(color: ink, width: 1.4),
  boxShadow: shadow
      ? const [BoxShadow(color: ink, offset: Offset(1.6, 2.5))]
      : null,
);

ThemeData journalTheme() {
  final outline = OutlineInputBorder(
    borderSide: const BorderSide(color: ink, width: 1.35),
    borderRadius: BorderRadius.circular(12),
  );
  return ThemeData(
    fontFamily: 'DM Sans',
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    scaffoldBackgroundColor: paper,
    colorScheme: ColorScheme.fromSeed(seedColor: forest).copyWith(
      primary: forest,
      secondary: brick,
      surface: white,
      onSurface: ink,
    ),
    dividerColor: rule,
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: label(14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: white,
      hintStyle: label(14, color: muted, weight: FontWeight.w400),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: outline,
      enabledBorder: outline,
      focusedBorder: outline.copyWith(
        borderSide: const BorderSide(color: forest, width: 2.2),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: forest,
      actionTextColor: straw,
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(
        fontFamily: 'DM Sans',
        color: white,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
