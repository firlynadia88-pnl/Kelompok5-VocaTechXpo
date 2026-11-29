import 'package:flutter/foundation.dart';

/// State tampilan global VOCA-TechXpo.
class AppAppearance {
  AppAppearance._();

  static final ValueNotifier<bool> isDarkMode = ValueNotifier<bool>(false);
  static final ValueNotifier<String> fontFamily =
      ValueNotifier<String>('Poppins');

  static const List<String> supportedFonts = <String>[
    'Poppins',
    'Roboto',
    'Space Grotesk',
    'Californian',
  ];

  static void setDarkMode(bool value) => isDarkMode.value = value;

  static void setFontFamily(String value) {
    if (supportedFonts.contains(value)) fontFamily.value = value;
  }
}
