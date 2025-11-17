import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:ecommerce_app/providers/cart_provider.dart';
import 'package:ecommerce_app/screens/auth_wrapper.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_app_check/firebase_app_check.dart';

// --- ECO-FRIENDLY COLOR PALETTE ---
const Color kEcoGreen = Color(0xFF2E7D32);      // Main eco green
const Color kLightEcoGreen = Color(0xFF4CAF50); // Lighter green
const Color kEcoBackground = Color(0xFFF1F8E9); // Very light green background
const Color kEcoBrown = Color(0xFF5D4037);      // Earth brown for accents
const Color kEcoTeal = Color(0xFF00796B);       // Teal for secondary elements
const Color kEcoLight = Color(0xFFE8F5E8);      // Light eco green for cards

void main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Activate App Check
  await FirebaseAppCheck.instance.activate(
    androidProvider: AndroidProvider.debug,
    appleProvider: AppleProvider.appAttest,
  );

  // Set web persistence
  if (kIsWeb) {
    await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
  }

  // Initialize Cart Provider
  final cartProvider = CartProvider();
  cartProvider.initializeAuthListener();

  runApp(
    ChangeNotifierProvider.value(
      value: cartProvider,
      child: const MyApp(),
    ),
  );

  FlutterNativeSplash.remove();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'EcoShop - Sustainable Shopping',
      // --- ECO-FRIENDLY THEME ---
      theme: ThemeData(
        // Color Scheme
        colorScheme: ColorScheme.fromSeed(
          seedColor: kEcoGreen,
          brightness: Brightness.light,
          primary: kEcoGreen,
          onPrimary: Colors.white,
          secondary: kEcoTeal,
          onSecondary: Colors.white,
          background: kEcoBackground,
          surface: Colors.white,
          onSurface: Color(0xFF1B5E20),
        ),
        useMaterial3: true,

        // Scaffold Background
        scaffoldBackgroundColor: kEcoBackground,

        // Typography
        textTheme: GoogleFonts.poppinsTextTheme(
          Theme.of(context).textTheme.copyWith(
            headlineLarge: const TextStyle(
              fontWeight: FontWeight.bold,
              color: kEcoGreen,
            ),
            headlineMedium: const TextStyle(
              fontWeight: FontWeight.w600,
              color: kEcoGreen,
            ),
            bodyLarge: const TextStyle(
              color: Color(0xFF1B5E20),
            ),
            bodyMedium: const TextStyle(
              color: Color(0xFF1B5E20),
            ),
          ),
        ),

        // App Bar Theme
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: kEcoGreen,
          elevation: 1,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: kEcoGreen,
            fontSize: 20,
            fontWeight: FontWeight.w600,
            fontFamily: 'Poppins',
          ),
          iconTheme: IconThemeData(color: kEcoGreen),
        ),

        // Elevated Button Theme
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: kEcoGreen,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 2,
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 16,
              fontFamily: 'Poppins',
            ),
          ),
        ),

        // Text Button Theme
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: kEcoGreen,
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontFamily: 'Poppins',
            ),
          ),
        ),

        // Outlined Button Theme
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: kEcoGreen,
            side: const BorderSide(color: kEcoGreen),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontFamily: 'Poppins',
            ),
          ),
        ),

        // Input Decoration Theme
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFC8E6C9)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFC8E6C9)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: kEcoGreen, width: 2.0),
          ),
          labelStyle: const TextStyle(color: kEcoGreen),
          hintStyle: const TextStyle(color: Color(0xFF81C784)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),

        // Card Theme - FIXED for Material 3
        cardTheme: CardThemeData(
          elevation: 2,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          margin: EdgeInsets.zero,
        ),

        // Dialog Theme - FIXED for Material 3
        dialogTheme: DialogThemeData(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 4,
        ),

        // Chip Theme
        chipTheme: ChipThemeData(
          backgroundColor: kEcoLight,
          selectedColor: kEcoGreen,
          secondarySelectedColor: kEcoGreen,
          labelStyle: const TextStyle(color: Color(0xFF1B5E20)),
          secondaryLabelStyle: const TextStyle(color: Colors.white),
          brightness: Brightness.light,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),

        // Floating Action Button Theme - FIXED for Material 3
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: kEcoGreen,
          foregroundColor: Colors.white,
        ),

        // Bottom Navigation Bar Theme
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: Colors.white,
          selectedItemColor: kEcoGreen,
          unselectedItemColor: Color(0xFF9E9E9E),
          elevation: 4,
        ),

        // SnackBar Theme
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: kEcoGreen,
          contentTextStyle: TextStyle(color: Colors.white),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
        ),

        // Progress Indicator Theme
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: kEcoGreen,
          circularTrackColor: Color(0xFFE8F5E8),
        ),

        // Divider Theme
        dividerTheme: const DividerThemeData(
          color: Color(0xFFE0E0E0),
          thickness: 1,
          space: 1,
        ),

        // Bottom Sheet Theme
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
          ),
        ),
      ),

      // REMOVED: Dark theme property completely
      // darkTheme: ThemeData(...),

      home: const AuthWrapper(),
    );
  }
}