import 'package:flutter/material.dart';

abstract final class CesarinColors {
  static const espresso = Color(0xFF32170F);
  static const ink = Color(0xFF2A1B16);
  static const gold = Color(0xFFFFB321);
  static const terracotta = Color(0xFFA4472A);
  static const cream = Color(0xFFFFF8EF);
  static const ivory = Color(0xFFFFFCF7);
  static const peach = Color(0xFFFFF0E3);
  static const outline = Color(0xFFD8BDA5);
  static const success = Color(0xFF2F6D48);
  static const warning = Color(0xFFB86012);
  static const danger = Color(0xFF9E3431);
  static const info = Color(0xFF356A80);
}

abstract final class CesarinSpacing {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

abstract final class CesarinRadius {
  static const small = 12.0;
  static const card = 18.0;
  static const featured = 24.0;
}

abstract final class CesarinBreakpoints {
  static const compact = 600.0;
  static const expanded = 960.0;

  static bool isCompact(double width) => width < compact;
  static bool isMedium(double width) => width >= compact && width < expanded;
  static bool isExpanded(double width) => width >= expanded;

  static int tableColumns(double width) {
    if (width >= 800) return 4;
    if (width >= 430) return 3;
    return 2;
  }

  static EdgeInsets pagePadding(double width) {
    if (width >= expanded) return const EdgeInsets.all(CesarinSpacing.lg);
    if (width >= compact) return const EdgeInsets.all(20);
    return const EdgeInsets.all(CesarinSpacing.sm);
  }
}

ThemeData buildCesarinTheme() {
  final baseScheme = ColorScheme.fromSeed(
    seedColor: CesarinColors.terracotta,
    brightness: Brightness.light,
  );
  final scheme = baseScheme.copyWith(
    primary: CesarinColors.gold,
    onPrimary: CesarinColors.espresso,
    primaryContainer: const Color(0xFFFFD982),
    onPrimaryContainer: CesarinColors.espresso,
    secondary: CesarinColors.terracotta,
    onSecondary: Colors.white,
    secondaryContainer: CesarinColors.peach,
    onSecondaryContainer: CesarinColors.ink,
    error: CesarinColors.danger,
    onError: Colors.white,
    surface: CesarinColors.ivory,
    onSurface: CesarinColors.ink,
    outline: CesarinColors.outline,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: CesarinColors.cream,
  );
  final textTheme = base.textTheme
      .apply(
        bodyColor: CesarinColors.ink,
        displayColor: CesarinColors.ink,
      )
      .copyWith(
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(
          fontSize: 17,
          height: 1.35,
        ),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(
          fontSize: 16,
          height: 1.35,
        ),
        labelLarge: base.textTheme.labelLarge?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      );

  final cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(CesarinRadius.card),
    side: const BorderSide(color: Color(0x33A4472A)),
  );

  return base.copyWith(
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 1,
      centerTitle: false,
      backgroundColor: CesarinColors.espresso,
      foregroundColor: CesarinColors.cream,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: textTheme.titleLarge?.copyWith(
        color: CesarinColors.cream,
        fontWeight: FontWeight.w800,
      ),
      iconTheme: const IconThemeData(
        color: CesarinColors.cream,
        size: 26,
      ),
      actionsIconTheme: const IconThemeData(
        color: CesarinColors.cream,
        size: 26,
      ),
    ),
    cardTheme: CardThemeData(
      color: CesarinColors.ivory,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      margin: const EdgeInsets.symmetric(
        horizontal: CesarinSpacing.xs,
        vertical: CesarinSpacing.xs / 2,
      ),
      shape: cardShape,
    ),
    listTileTheme: const ListTileThemeData(
      textColor: CesarinColors.ink,
      iconColor: CesarinColors.terracotta,
      contentPadding: EdgeInsets.symmetric(
        horizontal: CesarinSpacing.md,
        vertical: CesarinSpacing.xs,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 54),
        padding: const EdgeInsets.symmetric(
          horizontal: CesarinSpacing.lg,
          vertical: CesarinSpacing.sm,
        ),
        backgroundColor: CesarinColors.gold,
        foregroundColor: CesarinColors.espresso,
        disabledBackgroundColor: CesarinColors.outline,
        disabledForegroundColor: CesarinColors.ink,
        textStyle: textTheme.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CesarinRadius.small),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 54),
        padding: const EdgeInsets.symmetric(
          horizontal: CesarinSpacing.md,
          vertical: CesarinSpacing.sm,
        ),
        foregroundColor: CesarinColors.espresso,
        side: const BorderSide(color: CesarinColors.terracotta, width: 1.4),
        textStyle: textTheme.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CesarinRadius.small),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: CesarinColors.terracotta,
        textStyle: textTheme.labelLarge,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: CesarinColors.gold,
      foregroundColor: CesarinColors.espresso,
      elevation: 4,
      shape: StadiumBorder(),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: CesarinColors.ivory,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: CesarinSpacing.md,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CesarinRadius.small),
        borderSide: const BorderSide(color: CesarinColors.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CesarinRadius.small),
        borderSide: const BorderSide(color: CesarinColors.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CesarinRadius.small),
        borderSide: const BorderSide(
          color: CesarinColors.terracotta,
          width: 2,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: CesarinColors.espresso,
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: CesarinColors.peach,
      selectedColor: const Color(0xFFFFD982),
      side: const BorderSide(color: CesarinColors.outline),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CesarinRadius.small),
      ),
      labelStyle: textTheme.labelLarge,
    ),
    dividerTheme: const DividerThemeData(
      color: CesarinColors.outline,
      thickness: 1,
      space: CesarinSpacing.md,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: CesarinColors.ivory,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CesarinRadius.featured),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: CesarinColors.espresso,
      contentTextStyle: TextStyle(color: CesarinColors.cream, fontSize: 16),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
