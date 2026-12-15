import 'package:material_ui/material_ui.dart';

/// Bundled fonts (assets/fonts): Latin from Noto Sans, Telugu from Noto Sans Telugu.
/// Set on every style so a phone's custom system font is never used.
const kFontFamily = 'NotoSans';
const kFontFallback = ['NotoSansTelugu'];

TextStyle _font(TextStyle s) => s.copyWith(fontFamily: kFontFamily, fontFamilyFallback: kFontFallback);

/// For widgets whose `style` replaces the inherited text style instead of merging
/// with it (DropdownButton, menus): without this they fall back to the phone's font.
TextStyle appFont(TextStyle s) => _font(s);

/// High-contrast, large-target theme for low-end phones and outdoor use.
ThemeData buildTheme() {
  const green = Color(0xFF1B5E20);
  final scheme = ColorScheme.fromSeed(
    seedColor: green,
    primary: green,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: Colors.black,
  );
  const minTap = Size(64, 56);
  final base = ThemeData(
      useMaterial3: true, colorScheme: scheme, fontFamily: kFontFamily, fontFamilyFallback: kFontFallback);
  return base.copyWith(
    scaffoldBackgroundColor: Colors.white,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    // englishLike2021 carries font sizes, so scaling works (base.textTheme has none yet).
    textTheme: Typography.englishLike2021.merge(Typography.blackMountainView).apply(
      bodyColor: Colors.black,
      displayColor: Colors.black,
      fontSizeFactor: 1.15,
      fontFamily: kFontFamily,
      fontFamilyFallback: kFontFallback,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: green,
      foregroundColor: Colors.white,
      titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: Colors.white,
          fontFamily: kFontFamily, fontFamilyFallback: kFontFallback),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        textStyle: _font(const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: minTap,
        side: const BorderSide(color: green, width: 2),
        textStyle: _font(const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      labelStyle: _font(const TextStyle(fontSize: 18)),
    ),
    // Explicit colours: a theme labelStyle replaces the M3 default one entirely, so
    // without a colour here chip text inherited white (invisible on white chips).
    // Unselected = black on white with a grey border; selected = white on dark green.
    chipTheme: base.chipTheme.copyWith(
      labelStyle: _font(TextStyle(
        fontSize: 18,
        color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.disabled)
            ? const Color(0xFF616161)
            : s.contains(WidgetState.selected)
                ? Colors.white
                : Colors.black),
      )),
      backgroundColor: Colors.white,
      selectedColor: green,
      disabledColor: const Color(0xFFEEEEEE),
      checkmarkColor: Colors.white,
      iconTheme: const IconThemeData(color: Colors.black),
      side: WidgetStateBorderSide.resolveWith((s) => s.contains(WidgetState.selected)
          ? const BorderSide(color: green, width: 2)
          : const BorderSide(color: Color(0xFF616161), width: 1.5)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
    // Menus and dropdown lists draw in an overlay: give them the bundled fonts too.
    popupMenuTheme: PopupMenuThemeData(
      textStyle: _font(const TextStyle(fontSize: 18, color: Colors.black)),
      labelTextStyle: WidgetStateProperty.all(_font(const TextStyle(fontSize: 18, color: Colors.black))),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(textStyle: _font(const TextStyle(fontSize: 18, color: Colors.black))),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(textStyle: WidgetStateProperty.all(_font(const TextStyle(fontSize: 18)))),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      labelTextStyle: WidgetStateProperty.all(
        _font(const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      ),
    ),
  );
}
