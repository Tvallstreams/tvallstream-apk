// lib/main.dart - BUILD 198 - RESTAURADO TvAllStream (nao o Demo do Flutter)
import 'package:flutter/material.dart';
import 'welcome_page.dart';

void main() {
  runApp(const TvAllStreamApp());
}

class TvAllStreamApp extends StatelessWidget {
  const TvAllStreamApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TvAllStream',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A0A0A),
        primaryColor: const Color(0xFFFFD700),
      ),
      home: const WelcomePage(),
    );
  }
}
