// main.dart - BUILD 218 - APP COMPLETO - NAO E MINIMAL
import 'package:flutter/material.dart';
import 'welcome_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TvAllStreamApp());
}

class TvAllStreamApp extends StatelessWidget {
  const TvAllStreamApp({super.key});
  @override Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TvAllStream',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: const Color(0xFF0A0A0A)),
      home: const WelcomePage(),
    );
  }
}
