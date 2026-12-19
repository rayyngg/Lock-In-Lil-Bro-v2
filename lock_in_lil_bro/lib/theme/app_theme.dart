import 'package:flutter/material.dart';

class AppTheme {
  static const green = Color(0xFF27A36B);
  static const darkGreen = Color(0xFF004C3A);
  static const mint = Color(0xFFC0D8CD);
  static const lime = Color(0xFFC9FF9F);
  static const charcoal = Color(0xFF36584C);

  static ThemeData fromColors({
    required Color primary,
    required Color accent,
    required Color surface,
  }) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.light,
          surface: surface,
        ).copyWith(
          primary: primary,
          onPrimary: Colors.black,
          secondary: accent,
          surface: surface,
          onSurface: Colors.black,
          outline: darkGreen,
        );

    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(28),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: surface,
      fontFamily: 'DM Sans',
      textTheme: const TextTheme(
        displayLarge: TextStyle(fontWeight: FontWeight.w700),
        displayMedium: TextStyle(fontWeight: FontWeight.w700),
        headlineLarge: TextStyle(fontWeight: FontWeight.w700),
        headlineMedium: TextStyle(fontWeight: FontWeight.w700),
        headlineSmall: TextStyle(fontWeight: FontWeight.w700),
        titleLarge: TextStyle(fontWeight: FontWeight.w700),
        titleMedium: TextStyle(fontWeight: FontWeight.w700),
        bodyLarge: TextStyle(fontWeight: FontWeight.w500),
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        centerTitle: true,
        backgroundColor: primary,
        foregroundColor: darkGreen,
        toolbarHeight: 112,
        titleTextStyle: const TextStyle(
          color: darkGreen,
          fontSize: 34,
          fontWeight: FontWeight.w800,
        ),
        iconTheme: const IconThemeData(color: darkGreen, size: 32),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: primary,
        shape: rounded,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.black,
          minimumSize: const Size(160, 58),
          textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          shape: const StadiumBorder(),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: primary,
          foregroundColor: Colors.black,
          minimumSize: const Size(160, 58),
          textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          shape: const StadiumBorder(),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: primary,
        floatingLabelBehavior: FloatingLabelBehavior.never,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: const BorderSide(color: darkGreen, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 22,
          vertical: 20,
        ),
        hintStyle: const TextStyle(
          color: charcoal,
          fontWeight: FontWeight.w600,
        ),
      ),
      dividerColor: darkGreen,
      progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
    );
  }
}

class LockLeafMark extends StatelessWidget {
  const LockLeafMark({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Image.asset(
        'assets/images/lock_leaf_logo.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}
