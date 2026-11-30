import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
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
  Map<String, String>? userData;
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
      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;
      setState(() {
        mac = macController.text;
        loading = false;
        status = 'MODO TESTE LAPTOP - Digite o MAC do cliente';
      });
      return;
    }
    String m = mac;
    String key = deviceKey;
    try {
      final String androidId = await platform.invokeMethod('getAndroidId');
      if (androidId.isNotEmpty) {
        String clean = androidId.replaceAll(':', '').toLowerCase();
        if (clean.length >= 12) {
          m = '${clean.substring(0, 2)}:${clean.substring(2, 4)}:${clean.substring(4, 6)}:${clean.substring(6, 8)}:${clean.substring(8, 10)}:${clean.substring(10, 12)}';
          if (clean.length >= 14) m += ':${clean.substring(12, 14)}';
          if (clean.length >= 16) m += ':${clean.substring(14, 16)}';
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
    Future.delayed(const Duration(seconds: 1), _checkMac);
  }

  void _checkMac() {
    String currentMac = kIsWeb ? macController.text.trim().toLowerCase() : mac.toLowerCase();
    if (currentMac.isEmpty) {
      setState(() => status = 'Digite um MAC');
      return;
    }
    setState(() {
      checking = true;
      status = 'A verificar $currentMac...';
    });

    // Lista de MACs que tu ativaste no Appsmith public_mac_users
    // Cada aparelho tem MAC diferente enviado pelo cliente
    final Map<String, Map<String, String>> ativos = {
      '75:1b:48:6f:e1:d3:14:77': {'username': 'appteste', 'password': 'ea2eac0aee', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-11-23', 'title': 'app teste'},
      '00:11:22:33:44:55': {'username': 'teste 01', 'password': 'test', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-12-31', 'title': 'client teste'},
      '95:23:04:23:a6:c2': {'username': 'appteste', 'password': 'ea2eac0aee', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-11-23', 'title': 'Teste TVAll'},
      'b0:c0:fe:1c:fb:f8': {'username': 'appteste', 'password': 'test', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-11-23', 'title': 'TV Box Principal'},
      '54:0a:02:19:8d:5f': {'username': 'newtestapp', 'password': 'test', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-12-31', 'title': 'new test app'},
      'ce:37:31:66:cf:c6': {'username': 'appteste', 'password': 'ea2eac0aee', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-11-23', 'title': 'Box 1'},
      '3e:22:aa:2a:92:f6:d7:ff': {'username': 'appteste', 'password': 'ea2eac0aee', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-11-23', 'title': 'Box 2'},
    };

    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      bool found = ativos.containsKey(currentMac);
      Map<String, String>? data = ativos[currentMac];
      setState(() {
        checking = false;
        mac = currentMac;
        userData = data;
        status = found ? 'MAC ATIVADO! $currentMac' : 'MAC NAO ATIVADO: $currentMac';
      });
      if (found && data != null) {
        Future.delayed(Duration(seconds: kIsWeb ? 2 : 1), () {
          if (!mounted) return;
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeAfterActivationPage(macAddress: currentMac, userData: data)));
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Image.asset('assets/images/logo.png', width: 90, height: 90, errorBuilder: (c, e, s) => const Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 70)), const SizedBox(height: 20), const CircularProgressIndicator(color: Color(0xFFC5A000)), const SizedBox(height: 10), Text(kIsWeb ? 'Modo teste Windows...' : 'A ler MAC da box...', style: const TextStyle(color: Colors.white54, fontSize: 12))])),
      );
    }
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset('assets/images/logo.png', width: 80, height: 80, errorBuilder: (c, e, s) => const Icon(Icons.tv, color: Color(0xFFC5A000), size: 60)),
              const SizedBox(height: 12),
              const Text('TvAllStream', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              if (kIsWeb) Container(margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Colors.blue.withOpacity(0.2), borderRadius: BorderRadius.circular(20)), child: const Text('MODO TESTE LAPTOP WINDOWS - Cada MAC diferente!', style: TextStyle(color: Colors.lightBlueAccent, fontSize: 9))),
              const SizedBox(height: 20),
              Container(
                constraints: const BoxConstraints(maxWidth: 480),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFC5A000).withOpacity(0.5))),
                child: Column(
                  children: [
                    const Text('Seu MAC Address', style: TextStyle(color: Colors.white70, fontSize: 11)),
                    const SizedBox(height: 8),
                    if (kIsWeb) ...[
                      TextField(controller: macController, style: const TextStyle(color: Color(0xFFFFD700), fontSize: 14, fontWeight: FontWeight.bold), decoration: InputDecoration(hintText: 'Digite MAC do cliente: 75:1b:48:6f:e1:d3:14:77', hintStyle: const TextStyle(color: Colors.white30, fontSize: 10), filled: true, fillColor: Colors.black, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12)), onSubmitted: (_) => _checkMac()),
                      const SizedBox(height: 8),
                      Wrap(spacing: 4, children: ['75:1b:48:6f:e1:d3:14:77', '00:11:22:33:44:55', 'CE:37:31:66:CF:C6'].map((m) => ActionChip(label: Text(m, style: const TextStyle(fontSize: 8)), onPressed: () { macController.text = m; _checkMac(); })).toList()),
                    ] else ...[
                      Text(mac, style: const TextStyle(color: Color(0xFFFFD700), fontSize: 16, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                      const SizedBox(height: 6),
                      Text('Key: $deviceKey', style: const TextStyle(color: Color(0xFFFFD700), fontSize: 12)),
                    ],
                    const SizedBox(height: 16),
                    if (checking) ...[const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Color(0xFFC5A000), strokeWidth: 2)), const SizedBox(height: 8), Text(status, style: const TextStyle(color: Colors.white, fontSize: 12), textAlign: TextAlign.center)] else ...[
                      Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), decoration: BoxDecoration(color: status.contains('ATIVADO!') ? Colors.green.withOpacity(0.2) : (status.contains('NAO ATIVADO') ? Colors.red.withOpacity(0.2) : Colors.white10), borderRadius: BorderRadius.circular(8), border: Border.all(color: status.contains('ATIVADO!') ? Colors.green : (status.contains('NAO ATIVADO') ? Colors.red : Colors.transparent))), child: Text(status, style: TextStyle(color: status.contains('ATIVADO!') ? Colors.green : (status.contains('NAO ATIVADO') ? Colors.red : Colors.white70), fontSize: 13, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                      const SizedBox(height: 12),
                      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _checkMac, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFC5A000), padding: const EdgeInsets.symmetric(vertical: 12)), child: Text(kIsWeb ? 'Verificar (Teste Windows)' : 'Verificar Ativacao', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 13)))),
                      if (userData != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${userData!['dns_url']} - ${userData!['username']}', style: const TextStyle(color: Colors.white54, fontSize: 10), textAlign: TextAlign.center)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HomeAfterActivationPage extends StatefulWidget {
  final String macAddress;
  final Map<String, String> userData;
  const HomeAfterActivationPage({super.key, required this.macAddress, required this.userData});
  @override
  State<HomeAfterActivationPage> createState() => _HomeAfterActivationPageState();
}

class _HomeAfterActivationPageState extends State<HomeAfterActivationPage> {
  int focusedIndex = 0;
  final List<FocusNode> nodes = List.generate(8, (_) => FocusNode());
  @override
  void initState() { super.initState(); WidgetsBinding.instance.addPostFrameCallback((_) => nodes[0].requestFocus()); }
  @override
  void dispose() { for (var n in nodes) n.dispose(); super.dispose(); }
  void _select(int index) {
    final dnsUrl = widget.userData['dns_url'] ?? 'http://cf.tvallstream.net';
    final username = widget.userData['username'] ?? 'appteste';
    final password = widget.userData['password'] ?? 'ea2eac0aee';
    if (index == 0) Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress, initialFilter: 'LIVE', dnsUrl: dnsUrl, username: username, password: password)));
    else if (index == 1) Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress, initialFilter: 'MOVIES', dnsUrl: dnsUrl, username: username, password: password)));
    else if (index == 2) Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress, initialFilter: 'SERIES', dnsUrl: dnsUrl, username: username, password: password)));
    else if (index == 3) showDialog(context: context, builder: (_) => AlertDialog(backgroundColor: const Color(0xFF1A1A1A), title: const Text('Account', style: TextStyle(color: Colors.white)), content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Text('MAC: ${widget.macAddress}', style: const TextStyle(color: Color(0xFFFFD700))), Text('User: $username', style: const TextStyle(color: Colors.white)), Text('DNS: $dnsUrl', style: const TextStyle(color: Colors.white70, fontSize: 11)), Text('Expires: ${widget.userData['expire_date']}', style: const TextStyle(color: Colors.white))]), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK', style: TextStyle(color: Color(0xFFC5A000))))]));
    else if (index == 4) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => WelcomeFlowPlayStoreFixed()));
    else if (index == 6) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Reload $dnsUrl...'))); Future.delayed(const Duration(seconds: 1), () { if (!mounted) return; Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeAfterActivationPage(macAddress: widget.macAddress, userData: widget.userData))); }); }
    else if (index == 7) SystemNavigator.pop();
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Column(
        children: [
          Padding(padding: const EdgeInsets.only(top: 16, right: 20), child: Align(alignment: Alignment.centerRight, child: Text('Expires: ${widget.userData['expire_date']} - MAC: ${widget.macAddress} - ${widget.userData['username']}', style: const TextStyle(color: Colors.white, fontSize: 10)))),
          const SizedBox(height: 8),
          Image.asset('assets/images/logo.png', width: 70, height: 70, errorBuilder: (c, e, s) => const Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 50)),
          Expanded(child: Padding(padding: const EdgeInsets.all(20), child: Row(children: [Expanded(flex: 2, child: _card(0, 'Live', Icons.live_tv, true, false)), const SizedBox(width: 16), Expanded(flex: 2, child: Column(children: [Expanded(child: Row(children: [Expanded(child: _card(1, 'Movies', Icons.play_circle_outline, false, false)), const SizedBox(width: 12), Expanded(child: _card(2, 'Series', Icons.movie, false, false))])), const SizedBox(height: 12), Expanded(child: Row(children: [Expanded(child: _card(3, 'Account', Icons.people, false, false)), const SizedBox(width: 12), Expanded(child: _card(4, 'Change Playlist', Icons.swap_horiz, false, false))]))])), const SizedBox(width: 16), Expanded(flex: 1, child: Column(children: [Expanded(child: _card(5, 'Settings', Icons.settings, false, true)), const SizedBox(height: 12), Expanded(child: _card(6, 'Reload', Icons.refresh, false, true)), const SizedBox(height: 12), Expanded(child: _card(7, 'EXIT', Icons.exit_to_app, false, true))]))]))),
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
      onKeyEvent: (node, event) { if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA)) { _select(index); return KeyEventResult.handled; } return KeyEventResult.ignored; },
      child: GestureDetector(onTap: () => _select(index), child: AnimatedContainer(duration: const Duration(milliseconds: 120), decoration: BoxDecoration(color: focused ? const Color(0xFF8B0000) : const Color(0xFF7A1A1A), borderRadius: BorderRadius.circular(8), border: Border.all(color: focused ? Colors.white : Colors.transparent, width: focused ? 2 : 1)), child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: isLarge ? 50 : isSmall ? 24 : 32, color: Colors.white), SizedBox(height: isLarge ? 8 : 4), Text(title, style: TextStyle(color: Colors.white, fontSize: isLarge ? 16 : isSmall ? 10 : 12, fontWeight: FontWeight.bold), textAlign: TextAlign.center)])))),
    );
  }
}
