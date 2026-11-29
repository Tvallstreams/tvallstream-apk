import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'home_page_tv_final.dart';

class WelcomePageWithCheck extends StatefulWidget {
  final String macAddress;
  const WelcomePageWithCheck({super.key, required this.macAddress});

  @override
  State<WelcomePageWithCheck> createState() => _WelcomePageWithCheckState();
}

class _WelcomePageWithCheckState extends State<WelcomePageWithCheck> {
  final FocusNode enterFocus = FocusNode();
  bool isFocused = true;
  bool checking = false;
  String errorMsg = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      enterFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    enterFocus.dispose();
    super.dispose();
  }

  // Verifica se MAC esta ativado no Supabase via proxy Cloudflare
  Future<bool> _isMacActivated(String mac) async {
    try {
      // Tenta via proxy que ja tens: tvallstream-proxy.abiliorr.workers.dev
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 8);
      final uri = Uri.parse('https://tvallstream-proxy.abiliorr.workers.dev/?mac=$mac');
      final request = await client.getUrl(uri);
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      client.close();
      // Se proxy devolve 200 e tem playlist ou dados, esta ativado
      if (response.statusCode == 200 && body.isNotEmpty && !body.toLowerCase().contains('not found') && !body.toLowerCase().contains('not activated') && !body.toLowerCase().contains('inactive')) {
        return true;
      }
      // Se proxy devolve 403 / 404 / empty, nao esta ativado
      if (response.statusCode == 403 || response.statusCode == 404) return false;
      // Se proxy devolve algo mas vazio, considera nao ativado para seguranca
      if (body.trim().isEmpty || body.trim() == '[]') return false;
      return true;
    } catch (e) {
      // Se nao conseguir verificar (sem internet), NAO deixa entrar por seguranca
      // Mas para nao bloquear testes, se for erro de rede, mostra aviso
      return false;
    }
  }

  Future<void> _tryEnter() async {
    setState(() {
      checking = true;
      errorMsg = '';
    });

    bool activated = await _isMacActivated(widget.macAddress);

    if (!mounted) return;
    setState(() => checking = false);

    if (activated) {
      // MAC ativado -> entra para Home
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => HomePage(macAddress: widget.macAddress)),
      );
    } else {
      // MAC NAO ativado -> NAO faz login, fica na primeira pagina com erro
      setState(() {
        errorMsg = 'MAC NÃO ATIVADO\n\nEste MAC ${widget.macAddress} não está ativado no painel.\nAtiva no Appsmith em public_mac_users e tenta outra vez.';
      });
      // Volta foco para ENTRAR
      enterFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 100),
            const SizedBox(height: 15),
            const Text('TvAllStream', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
            const SizedBox(height: 30),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 18),
              decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFC5A000), width: 1)),
              child: Column(
                children: [
                  const Text('O TEU MAC', style: TextStyle(color: Colors.white38, fontSize: 11, letterSpacing: 2)),
                  const SizedBox(height: 8),
                  Text(widget.macAddress, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold, letterSpacing: 2)),
                ],
              ),
            ),
            const SizedBox(height: 30),
            if (errorMsg.isNotEmpty)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 40),
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(color: const Color(0xFF4A0000), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.red)),
                child: Text(errorMsg, style: const TextStyle(color: Colors.white, fontSize: 14), textAlign: TextAlign.center),
              ),
            if (errorMsg.isNotEmpty) const SizedBox(height: 20),
            Focus(
              focusNode: enterFocus,
              onFocusChange: (has) => setState(() => isFocused = has),
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.space)) {
                  if (!checking) _tryEnter();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: GestureDetector(
                onTap: () { if (!checking) _tryEnter(); },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 60, vertical: 18),
                  decoration: BoxDecoration(color: isFocused ? const Color(0xFFC5A000) : const Color(0xFF2A2A2A), borderRadius: BorderRadius.circular(12), border: Border.all(color: isFocused ? const Color(0xFFFFD700) : const Color(0xFF333333), width: isFocused ? 3 : 1)),
                  child: checking
                      ? const Row(mainAxisSize: MainAxisSize.min, children: [SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2)), SizedBox(width: 12), Text('A VERIFICAR MAC...', style: TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.bold))])
                      : Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.login, color: isFocused ? Colors.black : Colors.white, size: 24), const SizedBox(width: 12), Text('ENTRAR', style: TextStyle(color: isFocused ? Colors.black : Colors.white, fontSize: 20, fontWeight: FontWeight.bold))]),
                ),
              ),
            ),
            const SizedBox(height: 15),
            const Text('Usa as setas do comando e prime OK em ENTRAR', style: TextStyle(color: Colors.white38, fontSize: 12)),
            const SizedBox(height: 8),
            const Text('Se o MAC não estiver ativado, não entra', style: TextStyle(color: Colors.white24, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

class StartupPageWithWelcomeCheck extends StatefulWidget {
  const StartupPageWithWelcomeCheck({super.key});
  @override
  State<StartupPageWithWelcomeCheck> createState() => _StartupPageWithWelcomeCheckState();
}

class _StartupPageWithWelcomeCheckState extends State<StartupPageWithWelcomeCheck> {
  static const platform = MethodChannel('com.tvallstream/device');
  String macAddress = 'A ler...';
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _getMac();
  }

  Future<void> _getMac() async {
    String mac = '54:0A:02:19:8D:5F';
    try {
      final String androidId = await platform.invokeMethod('getAndroidId');
      if (androidId.isNotEmpty && androidId.length >= 12) {
        mac = '${androidId.substring(0, 2)}:${androidId.substring(2, 4)}:${androidId.substring(4, 6)}:${androidId.substring(6, 8)}:${androidId.substring(8, 10)}:${androidId.substring(10, 12)}'.toUpperCase();
      } else if (androidId.isNotEmpty) {
        mac = androidId;
      }
    } on PlatformException {
      mac = '54:0A:02:19:8D:5F';
    }
    if (!mounted) return;
    setState(() {
      macAddress = mac;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(backgroundColor: Color(0xFF0A0A0A), body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 80), SizedBox(height: 20), Text('TvAllStream', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)), SizedBox(height: 10), CircularProgressIndicator(color: Color(0xFFC5A000)), SizedBox(height: 20), Text('A ler MAC da box...', style: TextStyle(color: Colors.white38, fontSize: 12))]))),
    }
    return WelcomePageWithCheck(macAddress: macAddress);
  }
}
