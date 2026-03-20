import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/splash_screen.dart';
import 'screens/home_screen.dart';

void
main() {
  runApp(
    const WayzeApp(),
  );
}

class WayzeApp
    extends
        StatelessWidget {
  const WayzeApp({
    super.key,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    // Set system UI overlay style for government dark theme
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Color(
          0xFF0E1624,
        ),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );

    return MaterialApp(
      title: 'WAYZE - Traffic Management System',
      debugShowCheckedModeBanner: false,
      theme: _buildGovernmentTheme(),
      home: const SplashScreen(),
      routes: {
        '/home':
            (
              context,
            ) => const HomeScreen(),
      },
    );
  }

  /// Government-grade dark theme for traffic management system
  ThemeData _buildGovernmentTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,

      // Government color scheme
      colorScheme: const ColorScheme.dark(
        primary: Color(
          0xFF00BCD4,
        ), // Cyan accent for government systems
        secondary: Color(
          0xFF4FC3F7,
        ), // Light blue
        surface: Color(
          0xFF0E1624,
        ), // Dark navy background
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: Color(
          0xFFE8EAF6,
        ), // Light text
        error: Color(
          0xFFFF5252,
        ),
        outline: Color(
          0xFF37474F,
        ), // Subtle borders
      ),

      // Professional scaffold
      scaffoldBackgroundColor: const Color(
        0xFF0E1624,
      ),

      // Professional card theme
      cardTheme: const CardThemeData(
        color: Color(
          0xFF1A2332,
        ),
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(
              8,
            ),
          ),
          side: BorderSide(
            color: Color(
              0xFF37474F,
            ),
            width: 0.5,
          ),
        ),
      ),

      // Government-style app bar
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(
          0xFF0E1624,
        ),
        foregroundColor: Color(
          0xFFE8EAF6,
        ),
        elevation: 1,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Color(
            0xFFE8EAF6,
          ),
          letterSpacing: 0.5,
        ),
      ),

      // Professional input fields
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(
          0xFF1A2332,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            8,
          ),
          borderSide: const BorderSide(
            color: Color(
              0xFF37474F,
            ),
            width: 1,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            8,
          ),
          borderSide: const BorderSide(
            color: Color(
              0xFF37474F,
            ),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            8,
          ),
          borderSide: const BorderSide(
            color: Color(
              0xFF00BCD4,
            ),
            width: 2,
          ),
        ),
        labelStyle: const TextStyle(
          color: Color(
            0xFFB0BEC5,
          ),
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: const TextStyle(
          color: Color(
            0xFF78909C,
          ),
          fontSize: 14,
        ),
      ),

      // Government button style
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(
            0xFF00BCD4,
          ),
          foregroundColor: Colors.white,
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              8,
            ),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 16,
          ),
        ),
      ),

      // Professional text theme
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: Color(
            0xFFE8EAF6,
          ),
          letterSpacing: 0.5,
        ),
        headlineMedium: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Color(
            0xFFE8EAF6,
          ),
          letterSpacing: 0.25,
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Color(
            0xFFE8EAF6,
          ),
          letterSpacing: 0.15,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: Color(
            0xFFE8EAF6,
          ),
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: Color(
            0xFFE8EAF6,
          ),
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: Color(
            0xFFB0BEC5,
          ),
        ),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(
            0xFF00BCD4,
          ),
          letterSpacing: 0.5,
        ),
      ),

      // Divider theme for structured layout
      dividerTheme: const DividerThemeData(
        color: Color(
          0xFF37474F,
        ),
        thickness: 0.5,
        space: 1,
      ),
    );
  }
}
