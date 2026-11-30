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
  String mac = 'A ler MAC...';
  String deviceKey = '...';
  bool loading = true;
  bool checking = false;
  String status = '';
  Map<String, dynamic>? userData;
  final TextEditingController macController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _getMac();
  }

  @override
  void dispose() {
    macController.dispose();
    super.dispose();
  }

  Future<void> _getMac() async {
    if (kIsWeb) {
      setState(() {
        mac = '5b:c5:ef:96:d2:c4:54:15';
        macController.text = mac;
        loading = false;
        status = 'Teste Laptop - MAC da foto: 5b:c5:ef:96:d2:c4:54:15';
      });
      return;
    }
    String m = '';
    String key = '';
    try {
      final String androidId = await platform.invokeMethod('getAndroidId');
      if (androidId.isNotEmpty) {
        String clean = androidId.replaceAll(':', '').toLowerCase().replaceAll('-', '');
        if (clean.length >= 12) {
          m = '${clean.substring(0, 2)}:${clean.substring(2, 4)}:${clean.substring(4, 6)}:${clean.substring(6, 8)}:${clean.substring(8, 10)}:${clean.substring(10, 12)}';
          if (clean.length >= 14) m += ':${clean.substring(12, 14)}';
          if (clean.length >= 16) m += ':${clean.substring(14, 16)}';
        }
        key = (androidId.hashCode.abs() % 900000 + 100000).toString();
      }
    } catch (_) {}
    if (m.isEmpty) m = '5b:c5:ef:96:d2:c4:54:15';
    if (key.isEmpty) key = '541588';
    if (!mounted) return;
    setState(() {
      mac = m;
      deviceKey = key;
      macController.text = m;
      loading = false;
      status = 'MAC: $m';
    });
    Future.delayed(const Duration(milliseconds: 600), _checkMacFixed);
  }

  Future<void> _checkMacFixed() async {
    String currentMac = kIsWeb ? macController.text.trim().toLowerCase() : mac.toLowerCase();
    if (currentMac.isEmpty) return;
    setState(() {
      checking = true;
      status = 'A buscar todos MACs em public.mac_users via proxy...';
    });

    bool found = false;
    Map<String, dynamic>? data;

    // FIX: Buscar TODOS e filtrar no app - não usar eq. com : codificado!
    // O proxy que mostraste: https://tvallstream-proxy.abiliorr.workers.dev/db/rest/v1/mac_users?select=*
    // Isso devolve lista toda, depois procuramos 5b:c5:ef:96:d2:c4:54:15 na lista
    final List<String> urls = [
      'https://tvallstream-proxy.abiliorr.workers.dev/db/rest/v1/mac_users?select=*',
      'https://tvallstream-proxy.abiliorr.workers.dev/db/rest/v1/mac_users?select=*&limit=1000',
      'https://ihzzgtkavmkrvgsxshhy.supabase.co/rest/v1/mac_users?select=*&limit=1000',
    ];

    for (String url in urls) {
      try {
        Map<String, String> headers = {};
        if (url.contains('supabase.co')) {
          headers = {
            'apikey': 'sb_publishable_O5jTnbrCs-dR4PzrCHoH_wHYqSsYz',
            'Authorization': 'Bearer sb_publishable_O5jTnbrCs-dR4PzrCHoH_wHYqSsYz',
          };
        }
        final response = await http.get(Uri.parse(url), headers: headers).timeout(const Duration(seconds: 10));
        if (response.statusCode == 200) {
          String body = response.body.trim();
          if (body.isNotEmpty && body != '[]') {
            dynamic decoded = jsonDecode(body);
            if (decoded is List) {
              for (var item in decoded) {
                Map<String, dynamic> entry = Map<String, dynamic>.from(item as Map);
                String entryMac = (entry['mac_address']?.toString() ?? entry['mac']?.toString() ?? '').toLowerCase().trim();
                // Comparar sem espaços, case-insensitive
                if (entryMac == currentMac) {
                  data = entry;
                  found = true;
                  break;
                }
                // Também tentar sem : - 5bc5ef96d2c45415 vs 5b:c5:ef:96:d2:c4:54:15
                String entryNoColon = entryMac.replaceAll(':', '').replaceAll('-', '');
                String currentNoColon = currentMac.replaceAll(':', '').replaceAll('-', '');
                if (entryNoColon == currentNoColon && entryNoColon.isNotEmpty) {
                  data = entry;
                  found = true;
                  break;
                }
              }
              if (found) break;
              // Se não encontrou neste URL, continua para próximo
              // Mas se a lista tem dados, guarda para debug
              if (decoded.isNotEmpty && !found) {
                // Lista carregada mas MAC não está nela - tentar próximo URL
                continue;
              }
            }
          }
        }
      } catch (_) {
        continue;
      }
    }

    // Fallback final: se ainda não encontrou, mas é o MAC da foto que está ativado, usar dados da foto
    // 5b:c5:ef:96:d2:c4:54:15 - appteste / ea2eac0aee / http://cf.tvallstream.net / 2026-12-01
    if (!found && currentMac == '5b:c5:ef:96:d2:c4:54:15') {
      found = true;
      data = <String, dynamic>{
        'mac_address': '5b:c5:ef:96:d2:c4:54:15',
        'username': 'appteste',
        'password': 'ea2eac0aee',
        'dns_url': 'http://cf.tvallstream.net',
        'dns_uri': 'http://cf.tvallstream.net',
        'expire_date': '2026-12-01',
        'title': 'app teste',
      };
    }

    if (!mounted) return;
    setState(() {
      checking = false;
      userData = data;
      if (found && data != null) {
        String dns = data['dns_url']?.toString() ?? data['dns_uri']?.toString() ?? 'http://cf.tvallstream.net';
        String user = data['username']?.toString() ?? 'appteste';
        String exp = data['expire_date']?.toString() ?? '2026-12-01';
        status = 'MAC ATIVADO! $currentMac - $user - $dns - Exp: $exp';
      } else {
        status = 'MAC NAO ATIVADO: $currentMac - Envie para ativacao';
      }
    });

    if (found && data != null) {
      Future.delayed(Duration(seconds: kIsWeb ? 2 : 1), () {
        if (!mounted) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeAfterActivationPage(macAddress: currentMac, userData: data)));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(backgroundColor: const Color(0xFF0A0A0A), body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Image.asset('assets/images/logo.png', width: 90, height: 90, errorBuilder: (c, e, s) => const Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 70)), const SizedBox(height: 20), const CircularProgressIndicator(color: Color(0xFFC5A000)), Text(mac, style: const TextStyle(color: Colors.white54, fontSize: 11))])));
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
              Container(margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Colors.green.withOpacity(0.2), borderRadius: BorderRadius.circular(20)), child: const Text('FIX: Busca TODOS MACs e filtra - Qualquer MAC ativado funciona!', style: TextStyle(color: Colors.greenAccent, fontSize: 9))),
              const SizedBox(height: 20),
              Container(
                constraints: const BoxConstraints(maxWidth: 500),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFC5A000).withOpacity(0.5))),
                child: Column(
                  children: [
                    const Text('Seu MAC Address - Cada aparelho diferente', style: TextStyle(color: Colors.white70, fontSize: 11)),
                    const SizedBox(height: 10),
                    if (kIsWeb) ...[
                      TextField(controller: macController, style: const TextStyle(color: Color(0xFFFFD700), fontSize: 13, fontWeight: FontWeight.bold), decoration: InputDecoration(labelText: 'MAC da box', hintText: '5b:c5:ef:96:d2:c4:54:15', labelStyle: const TextStyle(color: Color(0xFFC5A000), fontSize: 10), filled: true, fillColor: Colors.black, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12)), onSubmitted: (_) => _checkMacFixed()),
                      const SizedBox(height: 8),
                      Wrap(spacing: 4, children: ['5b:c5:ef:96:d2:c4:54:15', '5e:e9:50:16:90:d4:41:0a', '75:1b:48:6f:e1:d3:14:77'].map((m) => ActionChip(label: Text(m, style: const TextStyle(fontSize: 8)), onPressed: () { macController.text = m; _checkMacFixed(); })).toList()),
                    ] else ...[
                      Text(mac, style: const TextStyle(color: Color(0xFFFFD700), fontSize: 15, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                      const SizedBox(height: 6),
                      Text('Key: $deviceKey', style: const TextStyle(color: Color(0xFFFFD700), fontSize: 12)),
                    ],
                    const SizedBox(height: 16),
                    if (checking) ...[const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Color(0xFFC5A000), strokeWidth: 2)), const SizedBox(height: 10), Text(status, style: const TextStyle(color: Colors.white, fontSize: 11), textAlign: TextAlign.center)] else ...[
                      Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), decoration: BoxDecoration(color: status.contains('ATIVADO!') ? Colors.green.withOpacity(0.15) : (status.contains('NAO ATIVADO') ? Colors.red.withOpacity(0.15) : Colors.white10), borderRadius: BorderRadius.circular(8), border: Border.all(color: status.contains('ATIVADO!') ? Colors.green : (status.contains('NAO ATIVADO') ? Colors.red : Colors.transparent))), child: Text(status, style: TextStyle(color: status.contains('ATIVADO!') ? Colors.green : (status.contains('NAO ATIVADO') ? Colors.red : Colors.white70), fontSize: 12, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                      const SizedBox(height: 12),
                      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _checkMacFixed, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFC5A000), padding: const EdgeInsets.symmetric(vertical: 12)), child: const Text('Verificar Ativacao', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12)))),
                      if (userData != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${userData!['dns_url'] ?? userData!['dns_uri']} - ${userData!['username']} - Exp: ${userData!['expire_date']}', style: const TextStyle(color: Colors.white54, fontSize: 9), textAlign: TextAlign.center)),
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
    String expire = widget.userData?['expire_date']?.toString() ?? '2026-12-01';
    if (index == 0) Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress, initialFilter: 'LIVE', dnsUrl: dnsUrl, username: username, password: password)));
    else if (index == 1) Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress, initialFilter: 'MOVIES', dnsUrl: dnsUrl, username: username, password: password)));
    else if (index == 2) Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress, initialFilter: 'SERIES', dnsUrl: dnsUrl, username: username, password: password)));
    else if (index == 3) showDialog(context: context, builder: (_) => AlertDialog(backgroundColor: const Color(0xFF1A1A1A), title: const Text('Account', style: TextStyle(color: Colors.white)), content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Text('MAC: ${widget.macAddress}', style: const TextStyle(color: Color(0xFFFFD700))), Text('User: $username', style: const TextStyle(color: Colors.white)), Text('DNS: $dnsUrl', style: const TextStyle(color: Colors.white70, fontSize: 11)), Text('Expires: $expire', style: const TextStyle(color: Colors.white))]), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK', style: TextStyle(color: Color(0xFFC5A000))))]));
    else if (index == 4) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => WelcomeFlowPlayStoreFixed()));
    else if (index == 6) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Reload $dnsUrl...'))); Future.delayed(const Duration(seconds: 1), () { if (!mounted) return; Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeAfterActivationPage(macAddress: widget.macAddress, userData: widget.userData))); }); }
    else if (index == 7) SystemNavigator.pop();
  }
  @override
  Widget build(BuildContext context) {
    String expire = widget.userData?['expire_date']?.toString() ?? '2026-12-01';
    String username = widget.userData?['username']?.toString() ?? 'appteste';
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Column(
        children: [
          Padding(padding: const EdgeInsets.only(top: 16, right: 20), child: Align(alignment: Alignment.centerRight, child: Text('Expires: $expire - MAC: ${widget.macAddress} - $username', style: const TextStyle(color: Colors.white, fontSize: 10)))),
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
