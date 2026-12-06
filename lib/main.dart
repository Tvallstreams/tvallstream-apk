// main.dart - BUILD 229 ANDROID
// Android, Android TV and Fire Stick
// Multilingual support and landscape orientation

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'welcome_page.dart';
import 'secure_session_storage.dart';
import 'language_controller.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const supabaseUrl =
      'https://ihzzgtkavmkrvgsxshhy.supabase.co';

  const supabaseKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  try {
    if (Platform.isAndroid) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);

      MediaKit.ensureInitialized();
    }

    await languageController.load();

    if (supabaseKey.isEmpty) {
      throw StateError('Configuracao em falta');
    }

    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseKey,
      authOptions: FlutterAuthClientOptions(
        localStorage: SecureSessionStorage(),
        autoRefreshToken: true,
      ),
    );

    runApp(const TvAllStreamApp());
  } catch (_) {
    runApp(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: Color(0xFF0A0A0A),
          body: Center(
            child: Text(
              'Unable to initialize TVAllstream.',
              style: TextStyle(
                color: Colors.redAccent,
                fontSize: 18,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TvAllStreamApp extends StatelessWidget {
  const TvAllStreamApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: languageController,
      builder: (context, child) {
        return MaterialApp(
          title: 'TvAllStream',
          debugShowCheckedModeBanner: false,

          locale: languageController.locale,

          localizationsDelegates:
              AppLocalizations.localizationsDelegates,

          supportedLocales:
              AppLocalizations.supportedLocales,

          theme: ThemeData(
            brightness: Brightness.dark,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFFFFD700),
              brightness: Brightness.dark,
            ),
            scaffoldBackgroundColor:
                const Color(0xFF0A0A0A),
          ),

          home: const WelcomePage(),
        );
      },
    );
  }
}
