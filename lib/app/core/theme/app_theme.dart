import 'package:flutter/material.dart';
class AppTheme {
  static const purple = Color(0xFF7357F5);
  static const ink = Color(0xFF242334);
  static const background = Color(0xFFF8F8FC);
  static final light = ThemeData(useMaterial3: true, scaffoldBackgroundColor: background,
    colorScheme: ColorScheme.fromSeed(seedColor: purple, primary: purple, surface: Colors.white),
    fontFamily: 'Roboto', appBarTheme: const AppBarTheme(backgroundColor: background, foregroundColor: ink, elevation: 0));
}
