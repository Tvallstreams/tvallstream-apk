// dashboard_page_final_fix.dart - BUILD 165 - LIVE + FILMES + SERIES + PLAYER FIX
// Cola este ficheiro em lib/dashboard_page.dart e faz commit

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

class DashboardPage extends StatefulWidget {
  final String dnsUrl;
  final String username;
  final String password;
  final String expireDate;
  final String mac;
  const DashboardPage({super.key, required this.dnsUrl, required this.username, required this.password, required this.expireDate, required this.mac});
  @override State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  String tab = 'live'; // live | vod | series
  List<dynamic> allItems = [];
  List<dynamic> categories = [];
  String selectedCatId = 'all';
  bool loading = true;
  int focusedIndex = 0;
  final FocusNode gridFocus = FocusNode();

  String get dns {
    var d = widget.dnsUrl.trim();
    if (d.endsWith('/')) d = d.substring(0, d.length - 1);
    // Para VIDEO usar sempre cf - tvallstream.net direto bloqueia cleartext no ExoPlayer
    if (d.contains('tvallstream.net') && !d.contains('cf.')) {
      d = d.replaceAll('tvallstream.net', 'cf.tvallstream.net');
    }
    return d;
  }
  String get dnsApi {
    var d = widget.dnsUrl.trim();
    if (d.endsWith('/')) d = d.substring(0, d.length - 1);
    return d;
  }

  @override void initState() { super.initState(); loadTab('live'); }

  Future<void> loadTab(String t) async {
    setState(() { tab = t; loading = true; selectedCatId = 'all'; focusedIndex = 0; });
    try {
      String action = t == 'live' ? 'get_live_streams' : t == 'vod' ? 'get_vod_streams' : 'get_series';
      String catAction = t == 'live' ? 'get_live_categories' : t == 'vod' ? 'get_vod_categories' : 'get_series_categories';
      final catRes = await http.get(Uri.parse('$dnsApi/player_api.php?username=${widget.username}&password=${widget.password}&action=$catAction')).timeout(const Duration(seconds: 15));
      final itemRes = await http.get(Uri.parse('$dnsApi/player_api.php?username=${widget.username}&password=${widget.password}&action=$action')).timeout(const Duration(seconds: 30));
      if (mounted) setState(() {
        categories = jsonDecode(catRes.body) is List ? jsonDecode(catRes.body) : [];
        allItems = jsonDecode(itemRes.body) is List ? jsonDecode(itemRes.body) : [];
        loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => loading = false);
    }
  }

  List<dynamic> get filtered {
    if (selectedCatId == 'all') return allItems;
    return allItems.where((e) {
      final cid = (e['category_id'] ?? e['category_ids'] ?? '').toString();
      return cid == selectedCatId;
    }).toList();
  }

  String streamUrl(dynamic item) {
    final id = item['stream_id'] ?? item['series_id'] ?? item['id'];
    if (tab == 'live') return '$dns/live/${widget.username}/${widget.password}/$id.m3u8';
    if (tab == 'vod') return '$dns/movie/${widget.username}/${widget.password}/$id.mp4';
    return '$dns/series/${widget.username}/${widget.password}/$id.mp4';
  }

  void openPlayer(dynamic item) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPage(title: item['name'] ?? 'Canal', url: streamUrl(item))));
  }

  @override Widget build(BuildContext context) {
    final items = filtered;
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Column(children: [
        // TOP BAR
        Container(color: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Row(children: [
          const Text('TvAllStream', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: Colors.black)),
          const Spacer(),
          Text('BUILD 165 - ${widget.mac}', style: const TextStyle(color: Colors.black, fontSize: 12)),
          const SizedBox(width: 12),
          Text('Expira ${widget.expireDate}', style: const TextStyle(color: Colors.black, fontSize: 12)),
        ])),
        // TABS - LIVE / FILMES / SERIES
        Container(color: const Color(0xFF1A1A1A), child: Row(children: [
          _tabBtn('live', '📺 LIVE (${tab == 'live' ? allItems.length : ''})'),
          _tabBtn('vod', '🎬 FILMES'),
          _tabBtn('series', '📺 SÉRIES'),
          const Spacer(),
          Text('DNS: $dnsApi', style: const TextStyle(color: Colors.grey, fontSize: 11)),
        ])),
        // CATEGORIES
        SizedBox(height: 48, child: ListView(scrollDirection: Axis.horizontal, children: [
          _catChip('all', 'TODAS'),
          ...categories.map((c) => _catChip(c['category_id'].toString(), c['category_name'] ?? '')),
        ])),
        // GRID
        Expanded(child: loading ? const Center(child: CircularProgressIndicator(color: Color(0xFFFFD700)))
          : items.isEmpty ? const Center(child: Text('Nenhum item nesta categoria', style: TextStyle(color: Colors.white)))
          : GridView.builder(padding: const EdgeInsets.all(12), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 6, childAspectRatio: 0.75, crossAxisSpacing: 10, mainAxisSpacing: 10), itemCount: items.length, itemBuilder: (ctx, i) {
            final it = items[i];
            final icon = (it['stream_icon'] ?? it['cover'] ?? '').toString();
            final focused = i == focusedIndex;
            return Focus(
              autofocus: i == 0,
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.select) { openPlayer(it); return KeyEventResult.handled; }
                return KeyEventResult.ignored;
              },
              child: GestureDetector(onTap: () => openPlayer(it), child: Container(
                decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(10), border: Border.all(color: focused ? const Color(0xFFFFD700) : Colors.transparent, width: 3)),
                child: Column(children: [
                  Expanded(child: ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(10)), child: icon.isNotEmpty && !icon.contains('lux') ? Image.network(icon, fit: BoxFit.cover, width: double.infinity, errorBuilder: (_,__,___) => _fallback(it)) : _fallback(it))),
                  Padding(padding: const EdgeInsets.all(6), child: Text(it['name'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 11))),
                ]),
              )),
            );
          })),
      ]),
    );
  }

  Widget _fallback(dynamic it) {
    final name = (it['name'] ?? '?').toString();
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    return Container(color: const Color(0xFF333333), child: Center(child: Text(initial, style: const TextStyle(color: Color(0xFFFFD700), fontSize: 32, fontWeight: FontWeight.bold))));
  }

  Widget _tabBtn(String id, String label) {
    final sel = tab == id;
    return Padding(padding: const EdgeInsets.all(6), child: ElevatedButton(
      style: ElevatedButton.styleFrom(backgroundColor: sel ? const Color(0xFFFFD700) : Colors.grey[800]),
      onPressed: () => loadTab(id),
      child: Text(label, style: TextStyle(color: sel ? Colors.black : Colors.white, fontWeight: FontWeight.bold)),
    ));
  }

  Widget _catChip(String id, String label) {
    final sel = selectedCatId == id;
    return Padding(padding: const EdgeInsets.all(6), child: ChoiceChip(label: Text(label, style: TextStyle(color: sel ? Colors.black : Colors.white)), selected: sel, selectedColor: const Color(0xFFFFD700), backgroundColor: Colors.grey[800], onSelected: (_) => setState(() { selectedCatId = id; focusedIndex = 0; })));
  }
}

class PlayerPage extends StatefulWidget {
  final String title; final String url;
  const PlayerPage({super.key, required this.title, required this.url});
  @override State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  VideoPlayerController? ctrl;
  String? error;
  @override void initState() { super.initState(); _init(); }
  Future<void> _init() async {
    try {
      // VideoPlayer com headers via networkUrl - ExoPlayer precisa de httpHeaders para Xtream
      final c = VideoPlayerController.networkUrl(Uri.parse(widget.url), httpHeaders: {'User-Agent': 'Mozilla/5.0', 'Referer': widget.url});
      await c.initialize();
      await c.play();
      if (mounted) setState(() => ctrl = c);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }
  @override void dispose() { ctrl?.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    return Scaffold(backgroundColor: Colors.black, appBar: AppBar(backgroundColor: Colors.black, title: Text(widget.title, style: const TextStyle(color: Colors.white)), leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.pop(context))),
      actions: [TextButton(onPressed: () { if (ctrl != null) { ctrl!.value.isPlaying ? ctrl!.pause() : ctrl!.play(); setState(() {}); } }, child: const Text('PAUSE / PLAY', style: TextStyle(color: Color(0xFFFFD700))))],
    ), body: Center(child: error != null ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.error, color: Colors.red, size: 48), const SizedBox(height: 12), Text('Erro: $error', style: const TextStyle(color: Colors.white), textAlign: TextAlign.center), const SizedBox(height: 8), Text('URL: ${widget.url}', style: const TextStyle(color: Colors.grey, fontSize: 11), textAlign: TextAlign.center), const SizedBox(height: 16), ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('VOLTAR'))]) : ctrl == null ? const CircularProgressIndicator(color: Color(0xFFFFD700)) : AspectRatio(aspectRatio: ctrl!.value.aspectRatio, child: VideoPlayer(ctrl!))));
  }
}
