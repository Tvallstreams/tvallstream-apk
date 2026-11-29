import 'package:flutter/material.dart';
import 'welcome_page_final_fixed.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TvAllStreamApp());
}

class TvAllStreamApp extends StatelessWidget {
  const TvAllStreamApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TvAllStream',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Color(0xFF0A0A0A),
        primaryColor: Color(0xFFC5A000),
        useMaterial3: true,
      ),
      home: const StartupFixed(),
    );
  }
}
