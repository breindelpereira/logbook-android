import 'package:material_ui/material_ui.dart';

class LogbookTheme {
  static const List<Color> loggerPalette = [
    Color(0xFF0F766E), // Teal
    Color(0xFF2563EB), // Blue
    Color(0xFFD97706), // Amber
    Color(0xFFDC2626), // Coral Red
    Color(0xFF059669), // Emerald
    Color(0xFF475569), // Slate
  ];

  static const List<Color> loggerPaletteDark = [
    Color(0xFF2DD4BF), // Bright Teal
    Color(0xFF60A5FA), // Sky Blue
    Color(0xFFFBBF24), // Warm Amber
    Color(0xFFF87171), // Soft Red
    Color(0xFF34D399), // Mint Green
    Color(0xFF94A3B8), // Light Slate
  ];

  static Color loggerColor(BuildContext context, int index) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final list = isDark ? loggerPaletteDark : loggerPalette;
    return list[index.abs() % list.length];
  }

  static ThemeData light() {
    const seed = Color(0xFF0F766E);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
      surface: const Color(0xFFFFFFFF),
    ).copyWith(
      surfaceContainerLowest: const Color(0xFFF6F7F8),
      surfaceContainerLow: const Color(0xFFF2F4F6),
      surfaceContainer: const Color(0xFFECEFF2),
      surfaceContainerHigh: const Color(0xFFE5E9EE),
      outlineVariant: const Color(0xFFE2E6EC),
    );
    return _baseTheme(scheme, const Color(0xFFF6F7F8));
  }

  static ThemeData dark() {
    const seed = Color(0xFF2DD4BF);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
      surface: const Color(0xFF14171A),
    ).copyWith(
      surfaceContainerLowest: const Color(0xFF0D1012),
      surfaceContainerLow: const Color(0xFF181C20),
      surfaceContainer: const Color(0xFF1E2328),
      surfaceContainerHigh: const Color(0xFF262C33),
      outlineVariant: const Color(0xFF2C333B),
    );
    return _baseTheme(scheme, const Color(0xFF0D1012));
  }

  static ThemeData _baseTheme(ColorScheme scheme, Color scaffoldBg) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 68,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
    );
  }
}
