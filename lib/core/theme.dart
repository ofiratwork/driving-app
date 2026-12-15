import 'package:material_ui/material_ui.dart';

class AppColors {
  static const blue = Color(0xff0b57b0);
  static const blueSoft = Color(0xffe8f0fb);
  static const ok = Color(0xff0f8a4b);
  static const red = Color(0xffe2242b);
  static const yellow = Color(0xffffc21a);
  static const ink = Color(0xff111a24);
  static const mute = Color(0xff4d5a68);
  static const card = Color(0xfff3f5f8);
  static const line = Color(0xffd9dee5);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.blue, primary: AppColors.blue),
    fontFamily: 'Heebo',
    scaffoldBackgroundColor: Colors.white,
  );
  const display = TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, color: AppColors.ink, height: 1.2);
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineLarge: display.copyWith(fontSize: 34, fontWeight: FontWeight.w800),
      headlineSmall: display.copyWith(fontSize: 22),
      titleLarge: display.copyWith(fontSize: 20),
      titleMedium: display.copyWith(fontSize: 17),
      bodyLarge: const TextStyle(fontSize: 16, height: 1.5, color: AppColors.ink),
      bodyMedium: const TextStyle(fontSize: 15, height: 1.5, color: AppColors.ink),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.blue,
      foregroundColor: Colors.white,
      titleTextStyle: TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w800, fontSize: 21, color: Colors.white),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 17),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: const BorderSide(color: AppColors.line, width: 2),
        foregroundColor: AppColors.ink,
        textStyle: const TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 17),
      ),
    ),
  );
}
