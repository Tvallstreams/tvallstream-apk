// welcome_page.dart - BUILD 178 - PAGINA ATIVACAO MAC + DISPOSITIVO
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard_page.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});
  @override State<WelcomePage> createState() => _WPage();
}

class _WPage extends State<WelcomePage> {
  String mac = 'a carregar...';
  String status = 'Pronto para verificar';
  String dnsUrl = '';
  String username = '';
  String password = '';
  String expire = '';
  bool loading = false;
  bool found = false;
  bool checked = false;

  @override void initState() {
    super.initState();
    _loadMac();
  }

  Future<void> _loadMac() async {
    final prefs = await SharedPreferences.getInstance();
    String? saved = prefs.getString('fixed_mac_address');
    if (saved == null || saved.isEmpty) {
      saved = 'c8:fb:df:6b:2f:fa:17:a4';
      await prefs.setString('fixed_mac_address', saved);
    }
    if (!mounted) return;
    setState(() => mac = saved!);
  }

  Future<void> _verify() async {
    setState(() {
      loading = true;
      status = 'A verificar licença...';
      checked = false;
      found = false;
    });
    try {
      final res = await http.get(
        Uri.parse('https://tvallstream-proxy.abiliorr.workers.dev/db/rest/v1/mac_users?select=*'),
        headers: {
          'apikey': 'sb_publishable_Q5JTnbrCs-dRi4PzrCHohA_wHVqSsYz',
          'Authorization': 'Bearer sb_publishable_Q5JTnbrCs-dRi4PzrCHohA_wHVqSsYz',
        },
      ).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) throw Exception('Proxy ${res.statusCode}');
      final List list = jsonDecode(res.body) is List ? jsonDecode(res.body) : [];
      final f = list.firstWhere(
        (e) => (e['mac_address'] ?? '').toString().toLowerCase() == mac.toLowerCase(),
        orElse: () => null,
      );
      if (!mounted) return;
      if (f == null) {
        setState(() {
          status = 'Dispositivo não registado';
          loading = false;
          checked = true;
          found = false;
        });
        return;
      }
      setState(() {
        dnsUrl = (f['dns_url'] ?? 'http://tvallstream.net').toString();
        username = (f['username'] ?? 'appteste').toString();
        password = (f['password'] ?? 'ea2eac0aee').toString();
        expire = (f['expire_date'] ?? '2026-12-01').toString();
        status = 'LICENÇA ATIVA - Expira $expire';
        loading = false;
        checked = true;
        found = true;
      });
    } catch (e) {
      if (mounted) setState(() { status = 'Erro: $e'; loading = false; checked = true; });
    }
  }

  void _enter() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => DashboardPage(
          mac: mac,
          dnsUrl: dnsUrl.isNotEmpty ? dnsUrl : 'http://tvallstream.net',
          username: username.isNotEmpty ? username : 'appteste',
          password: password.isNotEmpty ? password : 'ea2eac0aee',
          expireDate: expire.isNotEmpty ? expire : '2026-12-01',
        ),
      ),
    );
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Center(
        child: Container(
          width: 600,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1A),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFFD700), width: 2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                color: const Color(0xFFFFD700),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: const Text('TvAllStream - BUILD 178', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              const SizedBox(height: 20),
              const Text('DISPOSITIVO', style: TextStyle(color: Colors.grey, fontSize: 12, letterSpacing: 2)),
              const SizedBox(height: 6),
              const Text('Identificador exclusivo', style: TextStyle(color: Colors.white, fontSize: 13)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(color: const Color(0xFF2A2A2A), borderRadius: BorderRadius.circular(10)),
                child: Text(mac, style: const TextStyle(color: Color(0xFFFFD700), fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 1)),
              ),
              const SizedBox(height: 12),
              Text('Vinculado a este equipamento', style: const TextStyle(color: Colors.grey, fontSize: 12)),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: found ? Colors.green.withOpacity(0.2) : const Color(0xFF2A2A2A), borderRadius: BorderRadius.circular(8)),
                child: Text(status, style: TextStyle(color: found ? Colors.greenAccent : Colors.white, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              ),
              const SizedBox(height: 20),
              if (loading)
                const CircularProgressIndicator(color: Color(0xFFFFD700))
              else if (!checked)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    autofocus: true,
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(vertical: 14)),
                    onPressed: _verify,
                    child: const Text('VERIFICAR LICENÇA', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                )
              else if (found)
                Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        autofocus: true,
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(vertical: 14)),
                        onPressed: _enter,
                        child: const Text('ENTRAR ▶', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(onPressed: _verify, child: const Text('Verificar novamente', style: TextStyle(color: Colors.grey))),
                  ],
                )
              else
                Column(
                  children: [
                    const Text('Este MAC não está registado no painel.', style: TextStyle(color: Colors.redAccent, fontSize: 13), textAlign: TextAlign.center),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(vertical: 14)),
                        onPressed: _verify,
                        child: const Text('TENTAR NOVAMENTE', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
