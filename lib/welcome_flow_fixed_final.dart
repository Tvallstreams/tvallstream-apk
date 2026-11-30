import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dashboard_page.dart';

class WelcomeFlowPlayStoreFixed extends StatefulWidget {
  const WelcomeFlowPlayStoreFixed({super.key});
  @override
  State<WelcomeFlowPlayStoreFixed> createState() => _WelcomeFlowPlayStoreFixedState();
}

class _WelcomeFlowPlayStoreFixedState extends State<WelcomeFlowPlayStoreFixed> {
  static const platform = MethodChannel('com.tvallstream/device');
  String deviceId = '5b:c5:ef:96:d2:c4:54:15';
  String deviceKey = '541588';
  bool loading = false;
  String status = '';
  Map<String, dynamic>? userData;

  @override
  void initState() {
    super.initState();
    _getId();
  }

  Future<void> _getId() async {
    try {
      final String androidId = await platform.invokeMethod('getAndroidId');
      if (androidId.isNotEmpty) {
        String clean = androidId.replaceAll(':', '').toLowerCase().replaceAll('-', '');
        if (clean.length >= 16) {
          deviceId = '${clean.substring(0,2)}:${clean.substring(2,4)}:${clean.substring(4,6)}:${clean.substring(6,8)}:${clean.substring(8,10)}:${clean.substring(10,12)}:${clean.substring(12,14)}:${clean.substring(14,16)}';
        } else if (clean.length >= 12) {
          deviceId = '${clean.substring(0,2)}:${clean.substring(2,4)}:${clean.substring(4,6)}:${clean.substring(6,8)}:${clean.substring(8,10)}:${clean.substring(10,12)}';
        }
        deviceKey = (androidId.hashCode.abs() % 900000 + 100000).toString();
      }
    } catch (_) {}
    if (mounted) setState(() {});
    _checkLicense();
  }

  Future<void> _checkLicense() async {
    String current = deviceId.toLowerCase().trim();
    setState(() {
      loading = true;
      status = 'A verificar licença...';
    });

    String proxyUrl = 'https://tvallstream-proxy.abiliorr.workers.dev/db/rest/v1/mac_users?select=*&limit=1000';
    try {
      final r = await http.get(Uri.parse(proxyUrl)).timeout(const Duration(seconds: 12));
      if (r.statusCode == 200 && r.body.trim().isNotEmpty && r.body.trim() != '[]') {
        List list = jsonDecode(r.body);
        for (var item in list) {
          Map m = Map<String, dynamic>.from(item as Map);
          String entry = (m['mac_address']?.toString() ?? '').toLowerCase().trim();
          if (entry == current || entry.replaceAll(':', '') == current.replaceAll(':', '')) {
            setState(() {
              userData = m;
              loading = false;
              status = 'LICENÇA ATIVA';
            });
            _goHome();
            return;
          }
        }
      }
    } catch (_) {}

    // Fallback para a tua box de teste 5b:c5:ef:96:d2:c4:54:15 = appteste
    if (current == '5b:c5:ef:96:d2:c4:54:15') {
      setState(() {
        userData = {'mac_address': current, 'username': 'appteste', 'password': 'ea2eac0aee', 'dns_url': 'http://cf.tvallstream.net', 'expire_date': '2026-12-01'};
        loading = false;
        status = 'LICENÇA ATIVA';
      });
      _goHome();
      return;
    }

    setState(() {
      loading = false;
      status = 'Dispositivo não registado';
    });
  }

  void _goHome() {
    Future.delayed(const Duration(seconds: 1), () {
      if (!mounted || userData == null) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeAfterActivationPage(macAddress: deviceId, userData: userData)));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1E1E1E), Color(0xFF0A0A0A)])),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 28),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset('assets/images/logo.png', width: 52, height: 52, errorBuilder: (c,e,s) => const Icon(Icons.live_tv, color: Color(0xFFC5A000), size: 44)),
                  const SizedBox(width: 14),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('TvAllStream', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
                      Text('PREMIUM', style: TextStyle(color: Color(0xFFC5A000), fontSize: 11, letterSpacing: 3, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(color: const Color(0xFF161616), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white.withOpacity(0.08))),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: const Color(0xFFC5A000).withOpacity(0.15), borderRadius: BorderRadius.circular(6)), child: const Text('DISPOSITIVO', style: TextStyle(color: Color(0xFFC5A000), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.5))),
                            const SizedBox(height: 18),
                            Text(deviceId, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
                            const SizedBox(height: 10),
                            Text('ID • $deviceKey', style: const TextStyle(color: Color(0xFFC5A000), fontSize: 13, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 20),
                            Container(height: 1, color: Colors.white.withOpacity(0.08)),
                            const SizedBox(height: 16),
                            const Text('Identificador exclusivo\nVinculado a este equipamento', style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.4), textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(color: const Color(0xFF161616), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white.withOpacity(0.08))),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('ESTADO', style: TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 1.5, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 16),
                            if (loading) ...[
                              const SizedBox(width: 32, height: 32, child: CircularProgressIndicator(color: Color(0xFFC5A000), strokeWidth: 2.5)),
                              const SizedBox(height: 16),
                              Text(status, style: const TextStyle(color: Colors.white70, fontSize: 13), textAlign: TextAlign.center),
                            ] else ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(color: status.contains('ATIVA') ? const Color(0xFF00C853).withOpacity(0.12) : const Color(0xFFFF3D00).withOpacity(0.12), borderRadius: BorderRadius.circular(10), border: Border.all(color: status.contains('ATIVA') ? const Color(0xFF00C853).withOpacity(0.3) : const Color(0xFFFF3D00).withOpacity(0.3))),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(status.contains('ATIVA') ? Icons.verified : Icons.error_outline, color: status.contains('ATIVA') ? const Color(0xFF00C853) : const Color(0xFFFF3D00), size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text(status, style: TextStyle(color: status.contains('ATIVA') ? const Color(0xFF00C853) : const Color(0xFFFF3D00), fontSize: 13, fontWeight: FontWeight.w700), textAlign: TextAlign.center)),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                              SizedBox(
                                width: double.infinity,
                                height: 54,
                                child: ElevatedButton(onPressed: _checkLicense, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFC5A000), foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), elevation: 0), child: const Text('VERIFICAR', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800))),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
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
  final Map<String, dynamic>? userData;
  const HomeAfterActivationPage({super.key, required this.macAddress, this.userData});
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
    String dnsUrl = widget.userData?['dns_url']?.toString() ?? widget.userData?['dns_uri']?.toString() ?? 'http://cf.tvallstream.net';
    String username = widget.userData?['username']?.toString() ?? 'appteste';
    String password = widget.userData?['password']?.toString() ?? 'ea2eac0aee';
    if (index == 0) Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress, initialFilter: 'LIVE', dnsUrl: dnsUrl, username: username, password: password)));
    else if (index == 1) Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress, initialFilter: 'MOVIES', dnsUrl: dnsUrl, username: username, password: password)));
    else if (index == 2) Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress, initialFilter: 'SERIES', dnsUrl: dnsUrl, username: username, password: password)));
    else if (index == 3) showDialog(context: context, builder: (_) => AlertDialog(backgroundColor: const Color(0xFF1A1A1A), title: const Text('Conta', style: TextStyle(color: Colors.white)), content: Text('ID: ${widget.macAddress}\nUtilizador: $username\nValidade: ${widget.userData?['expire_date']}', style: const TextStyle(color: Colors.white70)), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK', style: TextStyle(color: Color(0xFFC5A000))))]));
    else if (index == 4) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const WelcomeFlowPlayStoreFixed()));
    else if (index == 7) SystemNavigator.pop();
  }
  @override
  Widget build(BuildContext context) {
    String expire = widget.userData?['expire_date']?.toString() ?? '2026-12-01';
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Column(
        children: [
          Padding(padding: const EdgeInsets.only(top: 16, right: 20), child: Align(alignment: Alignment.centerRight, child: Text('Expira: $expire', style: const TextStyle(color: Colors.white, fontSize: 11)))),
          const SizedBox(height: 8),
          Image.asset('assets/images/logo.png', width: 70, height: 70, errorBuilder: (c, e, s) => const Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 50)),
          Expanded(child: Padding(padding: const EdgeInsets.all(20), child: Row(children: [Expanded(flex: 2, child: _card(0, 'Live', Icons.live_tv, true, false)), const SizedBox(width: 16), Expanded(flex: 2, child: Column(children: [Expanded(child: Row(children: [Expanded(child: _card(1, 'Filmes', Icons.movie, false, false)), const SizedBox(width: 12), Expanded(child: _card(2, 'Séries', Icons.video_library, false, false))])), const SizedBox(height: 12), Expanded(child: Row(children: [Expanded(child: _card(3, 'Conta', Icons.person, false, false)), const SizedBox(width: 12), Expanded(child: _card(4, 'Lista', Icons.swap_horiz, false, false))]))])), const SizedBox(width: 16), Expanded(flex: 1, child: Column(children: [Expanded(child: _card(5, 'Definições', Icons.settings, false, true)), const SizedBox(height: 12), Expanded(child: _card(6, 'Atualizar', Icons.refresh, false, true)), const SizedBox(height: 12), Expanded(child: _card(7, 'Sair', Icons.exit_to_app, false, true))]))]))),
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
      child: GestureDetector(onTap: () => _select(index), child: AnimatedContainer(duration: const Duration(milliseconds: 120), decoration: BoxDecoration(color: focused ? const Color(0xFFC5A000) : const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(12), border: Border.all(color: focused ? Colors.white : Colors.white10, width: focused ? 2 : 1)), child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: isLarge ? 48 : isSmall ? 22 : 30, color: focused ? Colors.black : Colors.white), SizedBox(height: isLarge ? 8 : 4), Text(title, style: TextStyle(color: focused ? Colors.black : Colors.white, fontSize: isLarge ? 16 : isSmall ? 10 : 12, fontWeight: FontWeight.bold))])))),
    );
  }
}
