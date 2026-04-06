import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';

import 'core/state/app_state.dart';
import 'features/home/home_page.dart';

class AdhanApp extends StatelessWidget {
  const AdhanApp({required this.appState, super.key});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>.value(
      value: appState,
      child: Consumer<AppState>(
        builder: (_, state, __) => MaterialApp(
          title: 'Adhan',
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar', 'TN'),
          supportedLocales: const [
            Locale('ar', 'TN'),
            Locale('ar'),
            Locale('en'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          themeMode: state.themeMode,
          theme: _buildTheme(Brightness.light),
          darkTheme: _buildTheme(Brightness.dark),
          home: state.isInitializing ? const _SplashPage() : const HomePage(),
        ),
      ),
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final seed = isDark ? const Color(0xFF6FCF97) : const Color(0xFF0E7C63);
    final colorScheme =
        ColorScheme.fromSeed(seedColor: seed, brightness: brightness).copyWith(
          surface: isDark ? const Color(0xFF0B1F1A) : const Color(0xFFF7FBF9),
          onSurface: isDark ? const Color(0xFFEAF5F1) : const Color(0xFF13231F),
          onSurfaceVariant: isDark
              ? const Color(0xFFA8C1B8)
              : const Color(0xFF5C726B),
          primaryContainer: isDark
              ? const Color(0xFF17352D)
              : const Color(0xFFCEECDD),
          secondaryContainer: isDark
              ? const Color(0xFF15322B)
              : const Color(0xFFDCEFE6),
          outlineVariant: isDark
              ? const Color(0xFF26473D)
              : const Color(0xFFD0E2DA),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      textTheme:
          GoogleFonts.cairoTextTheme(
            ThemeData(brightness: brightness).textTheme,
          ).apply(
            bodyColor: colorScheme.onSurface,
            displayColor: colorScheme.onSurface,
          ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      dividerColor: colorScheme.outlineVariant.withValues(alpha: 0.5),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
    );
  }
}

class _SplashPage extends StatelessWidget {
  const _SplashPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Theme.of(context).colorScheme.primaryContainer,
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 280,
                height: 280,
                child: Lottie.asset(
                  'assets/animation/splash.json',
                  fit: BoxFit.contain,
                  repeat: true,
                  animate: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
