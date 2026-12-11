import 'package:flutter/material.dart';

const ink = Color(0xFF14161A);
const soft = Color(0xFF767B85);
const paper = Color(0xFFF6F5F1);
const brand = Color(0xFF2B3BE0);
const green = Color(0xFF12855A);
const amber = Color(0xFFB86E00);
const red = Color(0xFFD13A14);

/// Screen edge space. Used everywhere so the app feels open.
const gap = 24.0;

ThemeData appTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Geist',
    colorScheme: ColorScheme.fromSeed(seedColor: brand, primary: brand, surface: paper),
    scaffoldBackgroundColor: paper,
  );
  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      foregroundColor: ink,
      elevation: 0,
      titleTextStyle: TextStyle(fontFamily: 'Geist', fontSize: 22, fontWeight: FontWeight.w700, color: ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(64),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontFamily: 'Geist', fontSize: 19, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(60),
        shape: const StadiumBorder(),
        foregroundColor: ink,
        side: const BorderSide(color: Color(0xFFD9D7D0)),
        textStyle: const TextStyle(fontFamily: 'Geist', fontSize: 17, fontWeight: FontWeight.w600),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Color(0x1A2B3BE0),
      height: 76,
    ),
  );
}

const title = TextStyle(fontSize: 32, fontWeight: FontWeight.w800, height: 1.15, color: ink, letterSpacing: -0.5);
const big = TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ink);
const body = TextStyle(fontSize: 17, color: ink, height: 1.4);
const muted = TextStyle(fontSize: 15, color: soft, height: 1.4);
