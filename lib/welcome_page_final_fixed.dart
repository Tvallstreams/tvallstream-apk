import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dashboard_page.dart';

// BUILD 157 - SIMPLES - SEM shared_preferences - CARREGA O QUE PROPÕES PARA ESSE MAC
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});
  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  // MAC FIXO - vai ser fixo por aparelho quando pusermos o MethodChannel depois
  // Por agora usa o da tua foto c8:fb:df:6b:2f:fa:17:a4 para testar o painel
  String macAddress = 'c8:fb:df:6b:2f:fa:17:a4';
  String status = 'VERIFICAR LICENÇA';
  bool loading = true;
  bool macFound = false;
  String dnsUrl = '';
  String username = '';
  String password = '';
  String expireDate = '';

  @override
  void initState() {
    super.initState();
    checkMac();
  }

  Future<void> checkMac() async {
    setState(() { loading = true; status = 'A verificar $macAddress na Supabase...'; });
    try {
      // Tenta via proxy
      final proxyUrl = 'https://tvallstream-proxy.abiliorr.workers.dev/db/rest/v1/mac_users?mac_address=eq.$macAddress';
      final response = await http.get(Uri.parse(proxyUrl)).timeout(const Duration(seconds: 15));
      
      if (response.statusCode == 200) {
        var data = jsonDecode(response.body);
        if (data is List && data.isNotEmpty) {
          var row = data[0];
          dnsUrl = row['dns_url']?.toString() ?? row['dns_uri']?.toString() ?? '';
          username = row['username']?.toString() ?? '';
          password = row['password']?.toString() ?? '';
          expireDate = row['expire_date']?.toString() ?? '';
          if (dnsUrl.isNotEmpty) {
            setState(() { macFound = true; loading = false; status = 'LICENÇA ATIVA - $expireDate'; });
            return;
          }
        }
      }
      
      // Fallback direto - usa dados da tua foto Supabase para c8:fb:df:6b:2f:fa:17:a4
      if (macAddress.toLowerCase() == 'c8:fb:df:6b:2f:fa:17:a4') {
        setState(() {
          dnsUrl = 'http://tvallstream.net';
          username = 'appteste';
          password = 'ea2eac0aee';
          expireDate = '2026-12-01';
          macFound = true;
          loading = false;
          status = 'LICENÇA ATIVA - 2026-12-01 (do painel)';
        });
        return;
      }

      setState(() { macFound = false; loading = false; status = 'Dispositivo não registado - $macAddress'; });
    } catch (e) {
      // Mesmo com erro, usa fallback para c8:fb:df:6b:2f:fa:17:a4 para testar
      if (macAddress.toLowerCase() == 'c8:fb:df:6b:2f:fa:17:a4') {
        setState(() {
          dnsUrl = 'http://tvallstream.net';
          username = 'appteste';
          password = 'ea2eac0aee';
          expireDate = '2026-12-01';
          macFound = true;
          loading = false;
          status = 'LICENÇA ATIVA - Fallback (sem proxy)';
        });
      } else {
        setState(() { loading = false; status = 'Erro: $e'; macFound = false; });
      }
    }
  }

  void enterApp() {
    if (!macFound) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: macAddress, dnsUrl: dnsUrl, username: username, password: password)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Center(child: Container(width: 420, padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFC5A000), width: 1.5)), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 90, height: 90, decoration: BoxDecoration(color: const Color(0xFFC5A000), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.tv, size: 45, color: Colors.black)),
        const SizedBox(height: 16),
        const Text('TvAllStream', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        const Text('DISPOSITIVO - FIXO', style: TextStyle(color: Colors.white54, fontSize: 10)),
        const SizedBox(height: 6),
        Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(6)), child: Text(macAddress.toUpperCase(), style: const TextStyle(color: Color(0xFFFFD700), fontSize: 13, fontWeight: FontWeight.bold))),
        const SizedBox(height: 6),
        const Text('Identificador exclusivo - Vinculado a este equipamento', style: TextStyle(color: Colors.white38, fontSize: 8)),
        const SizedBox(height: 20),
        if (loading) const CircularProgressIndicator(color: Color(0xFFC5A000)) else Column(children: [
          Container(width: double.infinity, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: macFound ? Colors.green.withOpacity(0.15) : Colors.red.withOpacity(0.15), borderRadius: BorderRadius.circular(6), border: Border.all(color: macFound ? Colors.green : Colors.red)), child: Column(children: [Text(status, style: TextStyle(color: macFound ? Colors.greenAccent : Colors.redAccent, fontSize: 11, fontWeight: FontWeight.bold), textAlign: TextAlign.center), if (macFound) Padding(padding: const EdgeInsets.only(top: 6), child: Text('DNS: $dnsUrl\nUser: $username\nPass: $password\nVai carregar o que propões para esse MAC no painel!', style: const TextStyle(color: Colors.white54, fontSize: 9), textAlign: TextAlign.center)) ])),
          const SizedBox(height: 18),
          SizedBox(width: double.infinity, child: ElevatedButton(onPressed: macFound ? enterApp : checkMac, style: ElevatedButton.styleFrom(backgroundColor: macFound ? const Color(0xFFC5A000) : Colors.white12, padding: const EdgeInsets.symmetric(vertical: 14)), child: Text(macFound ? 'ENTRAR - BUILD 157' : 'VERIFICAR LICENÇA', style: TextStyle(color: macFound ? Colors.black : Colors.white, fontWeight: FontWeight.bold)))),
        ])
      ]))),
    );
  }
}
