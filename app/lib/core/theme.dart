import 'package:material_ui/material_ui.dart';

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
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  return base.copyWith(
    scaffoldBackgroundColor: Colors.white,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    // englishLike2021 carries font sizes, so scaling works (base.textTheme has none yet).
    textTheme: Typography.englishLike2021.merge(Typography.blackMountainView).apply(
      bodyColor: Colors.black,
      displayColor: Colors.black,
      fontSizeFactor: 1.15,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: green,
      foregroundColor: Colors.white,
      titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: Colors.white),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: minTap,
        side: const BorderSide(color: green, width: 2),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      labelStyle: TextStyle(fontSize: 18),
    ),
    chipTheme: base.chipTheme.copyWith(
      labelStyle: const TextStyle(fontSize: 18),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
  );
}
