import 'package:flutter/material.dart';

const sage = Color(0xFF87A08B);
const sageDark = Color(0xFF5E7864);
const sageBg = Color(0xFFF4F7F2);
const inkGreen = Color(0xFF2F3E33);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: sage, brightness: Brightness.light)
      .copyWith(primary: sageDark, surface: sageBg);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: sageBg,
    appBarTheme: const AppBarTheme(
      backgroundColor: sageBg,
      foregroundColor: inkGreen,
      elevation: 0,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      filled: true,
      fillColor: Colors.white,
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: sageDark,
      foregroundColor: Colors.white,
    ),
  );
}
