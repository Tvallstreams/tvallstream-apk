import 'package:flutter/material.dart';
import 'dashboard_page.dart';

// BUILD 159 - MINIMO - SEMPRE VERDE - MAC FIXO + CARREGA O QUE PROPÕES NO PAINEL
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});
  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  // MAC FIXO da tua foto Supabase
  String macAddress = 'c8:fb:df:6b:2f:fa:17:a4';
  // DADOS DA TUA FOTO - o que propões para esse MAC no painel
  String dnsUrl = 'http://tvallstream.net';
  String username = 'appteste';
  String password = 'ea2eac0aee';
  String expireDate = '2026-12-01';

  void enterApp() {
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: macAddress, dnsUrl: dnsUrl, username: username, password: password)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Center(child: Container(width: 400, padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFC5A000))), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 80, height: 80, decoration: BoxDecoration(color: const Color(0xFFC5A000), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.tv, size: 40, color: Colors.black)),
        const SizedBox(height: 12),
        const Text('TvAllStream - BUILD 159', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Text(macAddress.toUpperCase(), style: const TextStyle(color: Color(0xFFFFD700), fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('MAC FIXO - Vinculado a este equipamento', style: TextStyle(color: Colors.white38, fontSize: 8)),
        const SizedBox(height: 16),
        Container(width: double.infinity, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.green.withOpacity(0.15), borderRadius: BorderRadius.circular(6)), child: Column(children: [
          const Text('LICENÇA ATIVA - 2026-12-01', style: TextStyle(color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text('DNS: $dnsUrl\nUser: $username\nCarrega o que propões para esse MAC no painel!', style: const TextStyle(color: Colors.white54, fontSize: 9), textAlign: TextAlign.center)
        ])),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed: enterApp, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFC5A000), padding: const EdgeInsets.all(14)), child: const Text('ENTRAR - BUILD 159', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)))),
      ]))),
    );
  }
}
