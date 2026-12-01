// welcome_page.dart - BUILD 222 FIX - sem erro sintaxe - foco no ENTRAR
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard_page.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});
  @override
  State<WelcomePage> createState() => _WState();
}

class _WState extends State<WelcomePage> {
  final macCtrl = TextEditingController(text: 'c8:fb:df:6b:2f:fa:17:a4');
  bool loading = false;
  String msg = '';
  final FocusNode focusNode = FocusNode();
  int focusIdx = 1;

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) => focusNode.requestFocus());
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final m = p.getString('mac');
      if (m != null && m.isNotEmpty) {
        macCtrl.text = m;
        final d = p.getString('dns');
        final u = p.getString('username');
        final pw = p.getString('password');
        final e = p.getString('expire') ?? '';
        if (d != null && u != null && pw != null) {
          if (mounted) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => DashboardPage(mac: m, dnsUrl: d, username: u, password: pw, expireDate: e)));
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _go() async {
    final mac = macCtrl.text.trim().toLowerCase();
    if (mac.isEmpty) {
      setState(() => msg = 'Escreve MAC');
      return;
    }
    setState(() {
      loading = true;
      msg = '';
    });
    try {
      final url = Uri.parse('https://eiswyyxmpfeefpdlqjrh.supabase.co/rest/v1/public_mac_users?mac=eq.$mac&select=*');
      final r = await http.get(url, headers: {
        'apikey': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.[STRIPPED 127 bytes].0VhKZk0jQvZxYvZxYvZx',
        'Authorization': 'Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.[STRIPPED 127 bytes].0VhKZk0jQvZxYvZxYvZx'
      }).timeout(const Duration(seconds: 15));
      if (r.statusCode == 200) {
        final List data = jsonDecode(r.body);
        if (data.isEmpty) {
          setState(() {
            loading = false;
            msg = 'MAC nao encontrado';
          });
          return;
        }
        final u = data[0];
        final dns = (u['dns'] ?? 'http://tvallstream.net').toString();
        final user = (u['username'] ?? '').toString();
        final pass = (u['password'] ?? '').toString();
        final exp = (u['expire_date'] ?? '').toString();
        final p = await SharedPreferences.getInstance();
        await p.setString('mac', mac);
        await p.setString('dns', dns);
        await p.setString('username', user);
        await p.setString('password', pass);
        await p.setString('expire', exp);
        if (!mounted) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => DashboardPage(mac: mac, dnsUrl: dns, username: user, password: pass, expireDate: exp)));
      } else {
        setState(() {
          loading = false;
          msg = 'Erro ${r.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        loading = false;
        msg = 'Erro $e';
      });
    }
  }

  KeyEventResult _onKey(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.arrowUp || e.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() => focusIdx = focusIdx == 1 ? 0 : 1);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.select || e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.gameButtonA) {
      if (focusIdx == 1) _go();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Focus(
        focusNode: focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('TvAllStream', style: TextStyle(color: Color(0xFFFFD700), fontSize: 40, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              const Text('BUILD 222 - MAC FIXO FOCO ENTRAR', style: TextStyle(color: Colors.grey, fontSize: 10)),
              const SizedBox(height: 20),
              Container(
                width: 400,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(12)),
                child: Column(
                  children: [
                    TextField(
                      controller: macCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'MAC - c8:fb:df:6b:2f:fa:17:a4 neste disp',
                        labelStyle: TextStyle(color: focusIdx == 0 ? const Color(0xFFFFD700) : Colors.grey),
                        filled: true,
                        fillColor: Colors.black,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: loading ? null : _go,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: focusIdx == 1 ? Colors.white : const Color(0xFFFFD700),
                          padding: const EdgeInsets.symmetric(vertical: 18),
                        ),
                        child: loading ? const CircularProgressIndicator(color: Colors.black) : const Text('ENTRAR - BUILD 222', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                    ),
                    if (msg.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(msg, style: const TextStyle(color: Colors.redAccent)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text('Seta CIMA/BAIXO muda foco - OK entra direto sem teclado', style: TextStyle(color: Colors.grey, fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }
}
