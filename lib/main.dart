// main.dart - BUILD 227 WINDOWS

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'welcome_page.dart';
import 'secure_session_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const supabaseUrl =
      'https://ihzzgtkavmkrvgsxshhy.supabase.co';

  const supabaseKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  try {
    if (Platform.isWindows) {
      MediaKit.ensureInitialized();
    }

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
              'Erro ao inicializar a TVallstream.',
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
    return MaterialApp(
      title: 'TvAllStream',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor:
            const Color(0xFF0A0A0A),
      ),
      home: const WelcomePage(),
    );
  }
}
