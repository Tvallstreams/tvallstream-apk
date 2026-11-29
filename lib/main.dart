import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dashboard_page.dart';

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
        scaffoldBackgroundColor: const Color(0xFF0A0A0A),
        primaryColor: const Color(0xFFC5A000),
        useMaterial3: true,
      ),
      home: const StartupPage(),
    );
  }
}

class StartupPage extends StatefulWidget {
  const StartupPage({super.key});

  @override
  State<StartupPage> createState() => _StartupPageState();
}

class _StartupPageState extends State<StartupPage> {
  static const platform = MethodChannel('com.tvallstream/device');

  @override
  void initState() {
    super.initState();
    _getDeviceMac();
  }

  Future<void> _getDeviceMac() async {
    String macAddress = '54:0A:02:19:8D:5F';
    try {
      final String androidId = await platform.invokeMethod('getAndroidId');
      if (androidId.isNotEmpty && androidId.length >= 12) {
        macAddress = '${androidId.substring(0, 2)}:${androidId.substring(2, 4)}:${androidId.substring(4, 6)}:${androidId.substring(6, 8)}:${androidId.substring(8, 10)}:${androidId.substring(10, 12)}'.toUpperCase();
      } else if (androidId.isNotEmpty) {
        macAddress = androidId;
      }
    } on PlatformException {
      macAddress = '54:0A:02:19:8D:5F';
    }

    if (!mounted) return;
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => DashboardPage(macAddress: macAddress)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF0A0A0A),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 80),
            SizedBox(height: 20),
            Text('TvAllStream', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
            SizedBox(height: 10),
            CircularProgressIndicator(color: Color(0xFFC5A000)),
            SizedBox(height: 20),
            Text('A ler MAC da box...', style: TextStyle(color: Colors.white38, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
