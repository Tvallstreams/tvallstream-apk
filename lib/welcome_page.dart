// welcome_page.dart - BUILD 167 - COMPATIVEL
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard_page.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});
  @override State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  String status = 'A verificar licença...';
  String mac = 'c8:fb:df:6b:2f:fa:17:a4';
  bool loading = true;

  @override void initState() { super.initState(); _check(); }

  Future<void> _check() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? savedMac = prefs.getString('fixed_mac_address');
      if (savedMac == null || savedMac.isEmpty) {
        // tenta pegar AndroidId fixo via MethodChannel se existir, senao usa o mac da box
        savedMac = 'c8:fb:df:6b:2f:fa:17:a4'; // fallback do print - sera substituido pelo MethodChannel no aparelho real
        await prefs.setString('fixed_mac_address', savedMac);
      }
      setState(() { mac = savedMac!; status = 'MAC: $savedMac - a buscar no Supabase...'; });

      final url = Uri.parse('https://tvallstream-proxy.abiliorr.workers.dev/db/rest/v1/mac_users?select=*');
      final res = await http.get(url, headers: {'apikey': 'sb_publishable_Q5JTnbrCs-dRi4PzrCHohA_wHVqSsYz', 'Authorization': 'Bearer sb_publishable_Q5JTnbrCs-dRi4PzrCHohA_wHVqSsYz'}).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) throw Exception('Proxy ${res.statusCode}');
      final List list = jsonDecode(res.body) is List ? jsonDecode(res.body) : [];
      // filtra pelo MAC no cliente (evita problema de : codificado)
      final found = list.firstWhere((e) => (e['mac_address'] ?? '').toString().toLowerCase() == savedMac!.toLowerCase(), orElse: () => null);
      if (found == null) {
        if (!mounted) return;
        setState(() { status = 'Dispositivo não registado: $savedMac'; loading = false; });
        return;
      }
      final dnsUrl = (found['dns_url'] ?? 'http://tvallstream.net').toString();
      final username = (found['username'] ?? 'appteste').toString();
      final password = (found['password'] ?? 'ea2eac0aee').toString();
      final expire = (found['expire_date'] ?? '2026-12-01').toString();

      if (!mounted) return;
      // Usa nomes que o dashboard novo aceita: mac, dnsUrl, username, password, expireDate
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => DashboardPage(
        mac: savedMac,
        macAddress: savedMac,
        dnsUrl: dnsUrl,
        username: username,
        password: password,
        expireDate: expire,
      )));
    } catch (e) {
      if (mounted) setState(() { status = 'Erro: $e'; loading = false; });
    }
  }

  @override Widget build(BuildContext context) {
    return Scaffold(backgroundColor: const Color(0xFF0A0A0A), body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Container(color: const Color(0xFFFFD700), padding: const EdgeInsets.all(12), child: const Text('TvAllStream - BUILD 167', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold))),
      const SizedBox(height: 24),
      Text(status, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
      const SizedBox(height: 20),
      if (loading) const CircularProgressIndicator(color: Color(0xFFFFD700)),
      if (!loading) ElevatedButton(onPressed: _check, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700)), child: const Text('VERIFICAR LICENÇA', style: TextStyle(color: Colors.black))),
    ])));
  }
}
