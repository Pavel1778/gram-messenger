import 'package:flutter/material.dart';

class AppColors {
  static const darkBg        = Color(0xFF17212B);
  static const darkBg2       = Color(0xFF232E3C);
  static const darkBg3       = Color(0xFF1C2733);
  static const darkAccent    = Color(0xFF2B5278);
  static const darkAccentLt  = Color(0xFF5288C1);
  static const darkMsgOut    = Color(0xFF2B5278);
  static const darkMsgIn     = Color(0xFF182533);
  static const darkText      = Color(0xFFF0F0F0);
  static const darkText2     = Color(0xFF8F9AAB);
  static const darkOnline    = Color(0xFF4CD964);

  static const lightBg       = Color(0xFFF0F2F5);
  static const lightBg2      = Color(0xFFFFFFFF);
  static const lightAccent   = Color(0xFF2AABEE);
  static const lightMsgOut   = Color(0xFFEFFAFF);
  static const lightMsgIn    = Color(0xFFFFFFFF);
  static const lightText     = Color(0xFF000000);
  static const lightText2    = Color(0xFF8D8D93);
}

class AppTheme {
  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.darkBg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.darkAccentLt,
      secondary: AppColors.darkAccent,
      surface: AppColors.darkBg2,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.darkBg2,
      foregroundColor: AppColors.darkText,
      elevation: 0,
      titleTextStyle: TextStyle(color: AppColors.darkText, fontSize: 17, fontWeight: FontWeight.w600),
      iconTheme: IconThemeData(color: AppColors.darkText2),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.darkBg2,
      indicatorColor: AppColors.darkAccent,
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 11, color: AppColors.darkText2)),
    ),
    dividerColor: const Color(0xFF0E1621),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: AppColors.darkBg3,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
      hintStyle: const TextStyle(color: AppColors.darkText2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    ),
  );

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.lightBg,
    colorScheme: const ColorScheme.light(
      primary: AppColors.lightAccent,
      surface: AppColors.lightBg2,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.lightBg2,
      foregroundColor: AppColors.lightText,
      elevation: 0,
      titleTextStyle: TextStyle(color: AppColors.lightText, fontSize: 17, fontWeight: FontWeight.w600),
    ),
  );
}

// Extension for quick access
extension ThemeX on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get bgColor => isDark ? AppColors.darkBg : AppColors.lightBg;
  Color get bg2Color => isDark ? AppColors.darkBg2 : AppColors.lightBg2;
  Color get accentColor => isDark ? AppColors.darkAccentLt : AppColors.lightAccent;
  Color get textColor => isDark ? AppColors.darkText : AppColors.lightText;
  Color get text2Color => isDark ? AppColors.darkText2 : AppColors.lightText2;
  Color get msgOutColor => isDark ? AppColors.darkMsgOut : AppColors.lightMsgOut;
  Color get msgInColor => isDark ? AppColors.darkMsgIn : AppColors.lightMsgIn;
}
