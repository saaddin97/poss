import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'services/database.dart';
import 'views/login_screen.dart';
import 'providers/settings_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase();

  runApp(
    MultiProvider(
      providers: [
        Provider<AppDatabase>.value(value: db),
        ChangeNotifierProvider(
          create: (context) {
            final settingsProvider = SettingsProvider();
            settingsProvider.loadSettings(db);
            return settingsProvider;
          },
        ),
      ],
      child: const MyPosSystem(),
    ),
  );
}

class MyPosSystem extends StatelessWidget {
  const MyPosSystem({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'منظومة الغرياني',
      locale: const Locale('ar', 'AE'),
      supportedLocales: const [Locale('ar', 'AE')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      // === ثيم احترافي حديث (Modern Theme) ===
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF4F7FE),
        
        // الألوان الأساسية
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2B3674),
          primary: const Color(0xFF2B3674),
          secondary: const Color(0xFF4318FF),
          surface: Colors.white,
          // background: تم إزالتها لأنها قد تسبب مشاكل في النسخ الحديثة
        ),

        // تحسين الخطوط
        textTheme: GoogleFonts.almaraiTextTheme(Theme.of(context).textTheme),

        // تحسين شكل الـ AppBar
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF2B3674),
          elevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: Color(0xFF2B3674)),
          titleTextStyle: TextStyle(
            color: Color(0xFF2B3674), 
            fontSize: 20, 
            fontWeight: FontWeight.bold,
            fontFamily: 'Almarai',
          ),
        ),

        // تحسين شكل البطاقات (تم إزالة cardTheme اليدوي لمنع تضارب الأنواع)
        // Material 3 يعطي بطاقات جميلة تلقائياً

        // تحسين شكل حقول الإدخال (Inputs) لتكون عصرية
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.grey.shade200),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF4318FF), width: 2),
          ),
          labelStyle: TextStyle(color: Colors.grey.shade600),
          prefixIconColor: const Color(0xFF2B3674),
        ),

        // تحسين شكل الأزرار (Buttons)
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF4318FF),
            foregroundColor: Colors.white,
            elevation: 3,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
      ),
      
      home: const LoginScreen(),
    );
  }
}