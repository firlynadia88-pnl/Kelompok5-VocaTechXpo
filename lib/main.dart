import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_appearance.dart';
import 'screens/auth/splash_screen.dart';

const String _supabaseUrl = 'https://bptllbnxpuglooqdmmyv.supabase.co';
const String _supabasePublishableKey =
    'sb_publishable_QctjbhHmweqyiB74MLfRuA_Z2Xr-sNR';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // File .env berisi konfigurasi tambahan seperti GROQ_API_KEY.
  // Aplikasi tetap dapat dibuka jika .env belum tersedia.
  try {
    await dotenv.load(fileName: '.env');
  } catch (error) {
    debugPrint('Peringatan: file .env tidak berhasil dimuat: $error');
  }

  await Supabase.initialize(
    url: _supabaseUrl,
    publishableKey: _supabasePublishableKey,
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static const Color _primaryPurple = Color(0xFF6B21A8);

  ThemeData _buildTheme({
    required Brightness brightness,
    required String fontFamily,
  }) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _primaryPurple,
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: brightness == Brightness.dark
          ? const Color(0xFF0F172A)
          : const Color(0xFFF8FAFC),
      appBarTheme: AppBarTheme(
        backgroundColor: brightness == Brightness.dark
            ? const Color(0xFF172235)
            : Colors.white,
        foregroundColor:
            brightness == Brightness.dark ? Colors.white : const Color(0xFF1E293B),
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: brightness == Brightness.dark
            ? const Color(0xFF1E293B)
            : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppAppearance.isDarkMode,
      builder: (context, isDarkMode, _) {
        return ValueListenableBuilder<String>(
          valueListenable: AppAppearance.fontFamily,
          builder: (context, fontFamily, _) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'VOCA-TECHXPO',
              theme: _buildTheme(
                brightness: Brightness.light,
                fontFamily: fontFamily,
              ),
              darkTheme: _buildTheme(
                brightness: Brightness.dark,
                fontFamily: fontFamily,
              ),
              themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
              home: const SplashScreen(),
            );
          },
        );
      },
    );
  }
}
