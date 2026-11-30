import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'player_page.dart';

class DashboardPage extends StatefulWidget {
  final String macAddress;
  final String initialFilter;
  final String dnsUrl;
  final String username;
  final String password;
  const DashboardPage({super.key, required this.macAddress, this.initialFilter = 'LIVE', this.dnsUrl = 'http://cf.tvallstream.net', this.username = 'appteste', this.password = 'ea2eac0aee'});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  String selectedCategoryId = 'all';
  String selectedCategoryName = 'Todos';
  String currentMode = 'LIVE';
  int focusedCat = 0;
  int focusedCh = 0;
  List<FocusNode> catNodes = [];
  List<FocusNode> chNodes = [];
  List<Map<String, dynamic>> liveCats = [];
  List<Map<String, dynamic>> liveStreams = [];
  List<Map<String, dynamic>> vodCats = [];
  List<Map<String, dynamic>> vodStreams = [];
  List<Map<String, dynamic>> seriesCats = [];
  List<Map<String, dynamic>> seriesStreams = [];
  bool loading = true;
  String status = 'A carregar...';

  @override
  void initState() {
    super.initState();
    if (widget.initialFilter == 'MOVIES') currentMode = 'MOVIES';
    else if (widget.initialFilter == 'SERIES') currentMode = 'SERIES';
    for (int i = 0; i < 50; i++) catNodes.add(FocusNode());
    for (int i = 0; i < 200; i++) chNodes.add(FocusNode());
    _loadReal();
  }

  String get base {
    String b = widget.dnsUrl.trim();
    if (b.endsWith('/')) b = b.substring(0, b.length - 1);
    return b;
  }

  Future<void> _loadReal() async {
    setState(() { loading = true; status = 'A carregar REAIS de ${base}'; });
    Future<List<Map<String, dynamic>>> fetchList(String url) async {
      try {
        final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
        if (r.statusCode == 200) {
          dynamic d = jsonDecode(r.body);
          if (d is List) return d.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      } catch (_) {}
      return [];
    }
    final lc = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_live_categories');
    final ls = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_live_streams');
    final vc = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_vod_categories');
    final vs = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_vod_streams');
    final sc = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_series_categories');
    final ss = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_series');
    if (!mounted) return;
    setState(() {
      liveCats = lc; liveStreams = ls; vodCats = vc; vodStreams = vs; seriesCats = sc; seriesStreams = ss;
      loading = false;
      status = '${ls.length} Live • ${vs.length} Filmes • ${ss.length} Séries';
      final cats = currentMode == 'LIVE' ? lc : currentMode == 'MOVIES' ? vc : sc;
      if (cats.isNotEmpty) {
        selectedCategoryId = cats[0]['category_id']?.toString() ?? 'all';
        selectedCategoryName = cats[0]['category_name']?.toString() ?? currentMode;
      }
    });
  }

  List<Map<String, dynamic>> get cats => currentMode == 'LIVE' ? liveCats : currentMode == 'MOVIES' ? vodCats : seriesCats;
  List<Map<String, dynamic>> get items {
    final all = currentMode == 'LIVE' ? liveStreams : currentMode == 'MOVIES' ? vodStreams : seriesStreams;
    if (selectedCategoryId == 'all') return all;
    return all.where((e) => (e['category_id']?.toString() ?? '') == selectedCategoryId).toList();
  }

  void _play(Map<String, dynamic> ch) {
    final id = ch['stream_id']?.toString() ?? '';
    final name = ch['name']?.toString() ?? ch['title']?.toString() ?? 'Canal';
    String url = '';
    if (currentMode == 'LIVE') url = '$base/live/${widget.username}/${widget.password}/$id.m3u8';
    else if (currentMode == 'MOVIES') url = '$base/movie/${widget.username}/${widget.password}/$id.${ch['container_extension']?.toString() ?? 'mp4'}';
    else { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Série $name - em breve'))); return; }
    Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPage(streamUrl: url, channelName: name, macAddress: widget.macAddress)));
  }

  @override
  void dispose() { for (var n in catNodes) n.dispose(); for (var n in chNodes) n.dispose(); super.dispose(); }
  void _switchMode(String mode) { setState(() { currentMode = mode; focusedCat = 0; focusedCh = 0; }); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Column(children: [
        Container(color: const Color(0xFF1A1A1A), padding: const EdgeInsets.all(8), child: Row(children: [Expanded(child: Text('ID ${widget.macAddress} • $currentMode', style: const TextStyle(color: Colors.white70, fontSize: 10))), _btn('LIVE', currentMode == 'LIVE'), const SizedBox(width: 6), _btn('MOVIES', currentMode == 'MOVIES'), const SizedBox(width: 6), _btn('SERIES', currentMode == 'SERIES')])),
        Container(width: double.infinity, color: Colors.green.withOpacity(0.12), padding: const EdgeInsets.all(5), child: Text(status, style: const TextStyle(color: Colors.white70, fontSize: 9))),
        if (loading) const Expanded(child: Center(child: CircularProgressIndicator(color: Color(0xFFC5A000))))
        else Expanded(child: Row(children: [
          Container(width: 200, color: const Color(0xFF111111), child: ListView.builder(itemCount: cats.length, itemBuilder: (ctx, i) { final id = cats[i]['category_id']?.toString() ?? 'all'; final name = cats[i]['category_name']?.toString() ?? 'Sem nome'; final sel = id == selectedCategoryId; return GestureDetector(onTap: () => setState(() { selectedCategoryId = id; selectedCategoryName = name; }), child: Container(margin: const EdgeInsets.all(2), padding: const EdgeInsets.all(6), color: sel ? const Color(0xFFC5A000) : Colors.transparent, child: Text(name, style: TextStyle(color: sel ? Colors.black : Colors.white, fontSize: 10)))); })),
          Expanded(child: GridView.builder(padding: const EdgeInsets.all(8), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, childAspectRatio: 1.8, crossAxisSpacing: 6, mainAxisSpacing: 6), itemCount: items.length, itemBuilder: (ctx, i) { final it = items[i]; final name = it['name']?.toString() ?? 'Sem nome'; return GestureDetector(onTap: () => _play(it), child: Container(decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(5), border: Border.all(color: Colors.white10)), child: Center(child: Text(name, style: const TextStyle(color: Colors.white, fontSize: 8), textAlign: TextAlign.center)))); }))
        ]))
      ]),
    );
  }
  Widget _btn(String mode, bool active) => GestureDetector(onTap: () => _switchMode(mode), child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: active ? const Color(0xFFC5A000) : Colors.white12, borderRadius: BorderRadius.circular(3)), child: Text(mode, style: TextStyle(color: active ? Colors.black : Colors.white, fontSize: 9, fontWeight: FontWeight.bold))));
}
