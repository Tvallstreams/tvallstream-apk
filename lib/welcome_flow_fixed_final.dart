import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'dashboard_page.dart';

class WelcomeFlowPlayStoreFixed extends StatefulWidget {
  const WelcomeFlowPlayStoreFixed({super.key});
  @override
  State<WelcomeFlowPlayStoreFixed> createState() => _WelcomeFlowPlayStoreFixedState();
}

class _WelcomeFlowPlayStoreFixedState extends State<WelcomeFlowPlayStoreFixed> {
  static const platform = MethodChannel('com.tvallstream/device');
  String mac = '75:1b:48:6f:e1:d3:14:77';
  String deviceKey = '459190';
  bool loading = true;
  bool checking = false;
  String status = '';
  Map<String, dynamic>? userData;
  final TextEditingController macController = TextEditingController();

  @override
  void initState() {
    super.initState();
    macController.text = mac;
    _getMac();
  }

  @override
  void dispose() {
    macController.dispose();
    super.dispose();
  }

  Future<void> _getMac() async {
    if (kIsWeb) {
      await Future.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      setState(() {
        mac = macController.text.isNotEmpty ? macController.text : '75:1b:48:6f:e1:d3:14:77';
        loading = false;
        status = 'Modo Teste Windows/Web - Digite o MAC do cliente';
      });
      return;
    }

    String m = mac;
    String key = deviceKey;
    try {
      final String androidId = await platform.invokeMethod('getAndroidId');
      if (androidId.isNotEmpty && androidId.length >= 8) {
        String clean = androidId.replaceAll(':', '').toLowerCase();
        if (clean.length >= 12) {
          m = '${clean.substring(0, 2)}:${clean.substring(2, 4)}:${clean.substring(4, 6)}:${clean.substring(6, 8)}:${clean.substring(8, 10)}:${clean.substring(10, 12)}';
          if (clean.length >= 14) m += ':${clean.substring(12, 14)}';
          if (clean.length >= 16) m += ':${clean.substring(14, 16)}';
        } else {
          m = clean;
        }
        key = (androidId.hashCode.abs() % 900000 + 100000).toString();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      mac = m;
      deviceKey = key;
      macController.text = m;
      loading = false;
    });
    Future.delayed(const Duration(seconds: 1), _checkMacActivation);
  }

  Future<void> _checkMacActivation() async {
    String currentMac = kIsWeb ? macController.text.trim() : mac;
    if (currentMac.isEmpty) {
      setState(() => status = 'Digite um MAC para testar');
      return;
    }
    setState(() {
      mac = currentMac;
      checking = true;
      status = 'A verificar ativacao de $currentMac...';
    });

    try {
      bool found = false;
      Map<String, dynamic>? data;

      final proxyUrls = [
        'https://tvallstream-proxy.abiliorr.workers.dev/?mac=$currentMac',
        'https://tvallstream-proxy.abiliorr.workers.dev/api/mac?mac=$currentMac',
      ];

      for (var url in proxyUrls) {
        try {
          final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 4));
          if (response.statusCode == 200 && response.body.length > 5) {
            try {
              final decoded = jsonDecode(response.body);
              if (decoded is List && decoded.isNotEmpty) {
                data = Map<String, dynamic>.from(decoded[0] as Map);
                found = true;
                break;
              } else if (decoded is Map) {
                data = Map<String, dynamic>.from(decoded);
                found = true;
                break;
              }
            } catch (_) {}
          }
        } catch (_) {
          continue;
        }
      }

      if (!found) {
        final testMacs = <String, Map<String, String>>{
          '75:1b:48:6f:e1:d3:14:77': {'username': 'appteste', 'password': 'ea2eac0aee', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-11-23', 'title': 'app teste'},
          '00:11:22:33:44:55': {'username': 'teste 01', 'password': 'test', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-12-31', 'title': 'client teste'},
          '95:23:04:23:a6:c2': {'username': 'appteste', 'password': 'ea2eac0aee', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-11-23', 'title': 'Teste TVAll'},
          'b0:c0:fe:1c:fb:f8': {'username': 'appteste', 'password': 'test', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-11-23', 'title': 'TV Box Principal'},
          '54:0a:02:19:8d:5f': {'username': 'newtestapp', 'password': 'test', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-12-31', 'title': 'new test app'},
          'ce:37:31:66:cf:c6': {'username': 'appteste', 'password': 'ea2eac0aee', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-11-23', 'title': 'Box 1'},
          '3e:22:aa:2a:92:f6:d7:ff': {'username': 'appteste', 'password': 'ea2eac0aee', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-11-23', 'title': 'Box 2'},
        };
        final lower = currentMac.toLowerCase();
        if (testMacs.containsKey(lower)) {
          found = true;
          data = <String, dynamic>{'mac_address': currentMac, ...testMacs[lower]!};
        }
      }

      if (!mounted) return;
      setState(() {
        checking = false;
        userData = data;
        status = found ? 'MAC ATIVADO! $currentMac - ${data?['title'] ?? ''}' : 'MAC NAO ATIVADO: $currentMac';
      });

      if (found) {
        Future.delayed(Duration(seconds: kIsWeb ? 2 : 1), () {
          if (!mounted) return;
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeAfterActivationPage(macAddress: currentMac, userData: data)));
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        checking = false;
        status = 'Erro: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset('assets/images/logo.png', width: 100, height: 100, errorBuilder: (c, e, s) => const Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 80)),
              const SizedBox(height: 20),
              const CircularProgressIndicator(color: Color(0xFFC5A000)),
              const SizedBox(height: 10),
              Text(kIsWeb ? 'A carregar modo teste Windows...' : 'A ler MAC da box...', style: const TextStyle(color: Colors.white54, fontSize: 12)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset('assets/images/logo.png', width: 90, height: 90, errorBuilder: (c, e, s) => const Icon(Icons.tv, color: Color(0xFFC5A000), size: 70)),
              const SizedBox(height: 15),
              const Text('TvAllStream', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
              if (kIsWeb)
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: Colors.blue.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                  child: const Text('MODO TESTE LAPTOP WINDOWS - Sem reinstalar na box!', style: TextStyle(color: Colors.lightBlueAccent, fontSize: 10)),
                ),
              const SizedBox(height: 25),
              Container(
                constraints: const BoxConstraints(maxWidth: 500),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFC5A000).withOpacity(0.5))),
                child: Column(
                  children: [
                    const Text('Seu MAC Address (cada aparelho diferente)', style: TextStyle(color: Colors.white70, fontSize: 12)),
                    const SizedBox(height: 10),
                    if (kIsWeb) ...[
                      TextField(
                        controller: macController,
                        style: const TextStyle(color: Color(0xFFFFD700), fontSize: 16, fontWeight: FontWeight.bold),
                        decoration: InputDecoration(
                          hintText: 'Digite o MAC do cliente - Ex: 75:1b:48:6f:e1:d3:14:77',
                          hintStyle: const TextStyle(color: Colors.white30, fontSize: 11),
                          filled: true,
                          fillColor: Colors.black,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Color(0xFFC5A000))),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                        ),
                        onSubmitted: (_) => _checkMacActivation(),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        children: ['75:1b:48:6f:e1:d3:14:77', '00:11:22:33:44:55', '95:23:04:23:A6:C2', '54:0A:02:19:8D:5F', 'CE:37:31:66:CF:C6'].map((m) => ActionChip(label: Text(m, style: const TextStyle(fontSize: 9)), onPressed: () { macController.text = m; _checkMacActivation(); })).toList(),
                      ),
                    ] else ...[
                      Text(mac, style: const TextStyle(color: Color(0xFFFFD700), fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                      const SizedBox(height: 10),
                      Text('Device Key: $deviceKey', style: const TextStyle(color: Color(0xFFFFD700), fontSize: 14)),
                    ],
                    const SizedBox(height: 20),
                    if (checking) ...[
                      const CircularProgressIndicator(color: Color(0xFFC5A000), strokeWidth: 2),
                      const SizedBox(height: 10),
                      Text(status, style: const TextStyle(color: Colors.white, fontSize: 13), textAlign: TextAlign.center),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        decoration: BoxDecoration(
                          color: status.contains('ATIVADO!') ? Colors.green.withOpacity(0.2) : (status.contains('NAO ATIVADO') ? Colors.red.withOpacity(0.2) : Colors.white10),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: status.contains('ATIVADO!') ? Colors.green : (status.contains('NAO ATIVADO') ? Colors.red : Colors.transparent)),
                        ),
                        child: Text(status, style: TextStyle(color: status.contains('ATIVADO!') ? Colors.green : (status.contains('NAO ATIVADO') ? Colors.red : Colors.white70), fontSize: 14, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                      ),
                      const SizedBox(height: 15),
                      if (status.contains('NAO ATIVADO')) const Text('Envie este MAC para ativacao\nCada aparelho tem MAC diferente enviado pelo cliente', style: TextStyle(color: Colors.white54, fontSize: 11), textAlign: TextAlign.center),
                      const SizedBox(height: 15),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _checkMacActivation,
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFC5A000), padding: const EdgeInsets.symmetric(vertical: 14)),
                          child: Text(kIsWeb ? 'Verificar Ativacao (Teste Windows)' : 'Verificar Ativacao', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      if (kIsWeb) const Padding(padding: EdgeInsets.only(top: 10), child: Text('No Windows podes testar todos os MACs sem instalar na box!\nBasta colar o MAC que o cliente te enviou e clicar Verificar', style: TextStyle(color: Colors.white30, fontSize: 10), textAlign: TextAlign.center)),
                      if (userData != null && status.contains('ATIVADO!'))
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text('A carregar lista de ${userData!['dns_url']} com ${userData!['username']}/${userData!['password']}...', style: const TextStyle(color: Colors.white54, fontSize: 11), textAlign: TextAlign.center),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text('https://tvallstream.com/app/ - tvallstreams.github.io/tvallstream-apk/', style: TextStyle(color: Colors.white30, fontSize: 9), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

class HomeAfterActivationPage extends StatefulWidget {
  final String macAddress;
  final Map<String, dynamic>? userData;
  const HomeAfterActivationPage({super.key, required this.macAddress, this.userData});
  @override
  State<HomeAfterActivationPage> createState() => _HomeAfterActivationPageState();
}

class _HomeAfterActivationPageState extends State<HomeAfterActivationPage> {
  int focusedIndex = 0;
  final List<FocusNode> nodes = List.generate(8, (_) => FocusNode());
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => nodes[0].requestFocus());
  }
  @override
  void dispose() {
    for (var n in nodes) n.dispose();
    super.dispose();
  }
  void _select(int index) {
    final dnsUrl = widget.userData?['dns_url'] ?? 'http://cf.tvallstream.net';
    final username = widget.userData?['username'] ?? 'appteste';
    final password = widget.userData?['password'] ?? 'ea2eac0aee';
    if (index == 0) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress, initialFilter: 'LIVE', dnsUrl: dnsUrl, username: username, password: password)));
    } else if (index == 1) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress, initialFilter: 'MOVIES', dnsUrl: dnsUrl, username: username, password: password)));
    } else if (index == 2) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress, initialFilter: 'SERIES', dnsUrl: dnsUrl, username: username, password: password)));
    } else if (index == 3) {
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          title: const Text('Account', style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('MAC: ${widget.macAddress}', style: const TextStyle(color: Color(0xFFFFD700))),
              Text('Username: $username', style: const TextStyle(color: Colors.white)),
              Text('DNS: $dnsUrl', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              Text('Expires: ${widget.userData?['expire_date'] ?? '30/06/2027'}', style: const TextStyle(color: Colors.white)),
              const Text('Version: v3.9', style: TextStyle(color: Colors.white)),
            ],
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK', style: TextStyle(color: Color(0xFFC5A000))))],
        ),
      );
    } else if (index == 4) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => WelcomeFlowPlayStoreFixed()));
    } else if (index == 6) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Reloading playlist from $dnsUrl...')));
      Future.delayed(const Duration(seconds: 1), () {
        if (!mounted) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeAfterActivationPage(macAddress: widget.macAddress, userData: widget.userData)));
      });
    } else if (index == 7) {
      SystemNavigator.pop();
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Column(
        children: [
          Padding(padding: const EdgeInsets.only(top: 20, right: 25), child: Align(alignment: Alignment.centerRight, child: Text('Expires: ${widget.userData?['expire_date'] ?? '30/06/2027'} - MAC: ${widget.macAddress} - ${widget.userData?['username'] ?? 'appteste'} - TESTE WINDOWS', style: const TextStyle(color: Colors.white, fontSize: 11)))),
          const SizedBox(height: 10),
          Image.asset('assets/images/logo.png', width: 80, height: 80, errorBuilder: (c, e, s) => const Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 60)),
          const SizedBox(height: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
              child: Row(
                children: [
                  Expanded(flex: 2, child: _card(0, 'Live', Icons.live_tv, true, false)),
                  const SizedBox(width: 20),
                  Expanded(
                    flex: 2,
                    child: Column(
                      children: [
                        Expanded(child: Row(children: [Expanded(child: _card(1, 'Movies', Icons.play_circle_outline, false, false)), const SizedBox(width: 15), Expanded(child: _card(2, 'Series', Icons.movie, false, false))])),
                        const SizedBox(height: 15),
                        Expanded(child: Row(children: [Expanded(child: _card(3, 'Account', Icons.people, false, false)), const SizedBox(width: 15), Expanded(child: _card(4, 'Change Playlist', Icons.swap_horiz, false, false))])),
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(flex: 1, child: Column(children: [Expanded(child: _card(5, 'Settings', Icons.settings, false, true)), const SizedBox(height: 15), Expanded(child: _card(6, 'Reload', Icons.refresh, false, true)), const SizedBox(height: 15), Expanded(child: _card(7, 'EXIT', Icons.exit_to_app, false, true))]))),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10, left: 20, right: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Image.asset('assets/images/logo.png', width: 40, height: 40, errorBuilder: (c, e, s) => const Icon(Icons.tv, color: Color(0xFFC5A000), size: 30)),
                Text('v3.9 - ${widget.userData?['dns_url'] ?? 'http://cf.tvallstream.net'} - ${widget.userData?['username'] ?? 'appteste'} - Laptop Teste', style: const TextStyle(color: Colors.white54, fontSize: 10)),
                const Text('v3.9', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
    );
  }
  Widget _card(int index, String title, IconData icon, bool isLarge, bool isSmall) {
    bool focused = focusedIndex == index;
    return Focus(
      focusNode: nodes[index],
      autofocus: index == 0,
      onFocusChange: (has) { if (has) setState(() => focusedIndex = index); },
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA || event.logicalKey == LogicalKeyboardKey.space)) {
          _select(index);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        onTap: () => _select(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(color: focused ? const Color(0xFF8B0000) : const Color(0xFF7A1A1A), borderRadius: BorderRadius.circular(8), border: Border.all(color: focused ? Colors.white : Colors.transparent, width: focused ? 3 : 1)),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: isLarge ? 70 : isSmall ? 28 : 40, color: Colors.white),
                SizedBox(height: isLarge ? 10 : 6),
                Text(title, style: TextStyle(color: Colors.white, fontSize: isLarge ? 18 : isSmall ? 12 : 14, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
