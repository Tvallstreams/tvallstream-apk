// welcome_page.dart - BUILD 177 - FIX String? -> String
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
  String status = 'A verificar licença...';
  String mac = 'c8:fb:df:6b:2f:fa:17:a4';
  bool loading = true;

  @override void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? saved = prefs.getString('fixed_mac_address');
      if (saved == null || saved.isEmpty) {
        saved = 'c8:fb:df:6b:2f:fa:17:a4';
        await prefs.setString('fixed_mac_address', saved);
      }
      final String fixedMac = saved;
      if (!mounted) return;
      setState(() {
        mac = fixedMac;
        status = 'MAC $fixedMac - a buscar no Supabase...';
      });

      final res = await http.get(
        Uri.parse('https://tvallstream-proxy.abiliorr.workers.dev/db/rest/v1/mac_users?select=*'),
        headers: {
          'apikey': 'sb_publishable_Q5JTnbrCs-dRi4PzrCHohA_wHVqSsYz',
          'Authorization': 'Bearer sb_publishable_Q5JTnbrCs-dRi4PzrCHohA_wHVqSsYz',
        },
      ).timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) throw Exception('Proxy ${res.statusCode}');
      final List list = jsonDecode(res.body) is List ? jsonDecode(res.body) : [];
      final found = list.firstWhere(
        (e) => (e['mac_address'] ?? '').toString().toLowerCase() == fixedMac.toLowerCase(),
        orElse: () => null,
      );

      if (found == null) {
        if (!mounted) return;
        setState(() {
          status = 'Dispositivo não registado: $fixedMac';
          loading = false;
        });
        return;
      }

      final String dnsUrl = (found['dns_url'] ?? 'http://tvallstream.net').toString();
      final String username = (found['username'] ?? 'appteste').toString();
      final String password = (found['password'] ?? 'ea2eac0aee').toString();
      final String expire = (found['expire_date'] ?? '2026-12-01').toString();

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => DashboardPage(
            mac: fixedMac,
            dnsUrl: dnsUrl,
            username: username,
            password: password,
            expireDate: expire,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          status = 'Erro: $e';
          loading = false;
        });
      }
    }
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              color: const Color(0xFFFFD700),
              padding: const EdgeInsets.all(12),
              child: const Text('TvAllStream - BUILD 177', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 20),
            Text(status, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
            const SizedBox(height: 20),
            if (loading)
              const CircularProgressIndicator(color: Color(0xFFFFD700))
            else
              ElevatedButton(
                onPressed: _check,
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700)),
                child: const Text('VERIFICAR LICENÇA', style: TextStyle(color: Colors.black)),
              ),
          ],
        ),
      ),
    );
  }
}
