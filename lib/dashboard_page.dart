// dashboard_page.dart - BUILD 176 - GREEN FORMATADO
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
  const DashboardPage({
    super.key,
    required this.mac,
    this.dnsUrl = 'http://tvallstream.net',
    this.username = 'appteste',
    this.password = 'ea2eac0aee',
    this.expireDate = '2026-12-01',
  });
  @override State<DashboardPage> createState() => _DashboardState();
}

class _DashboardState extends State<DashboardPage> {
  String tab = 'live';
  List allItems = [];
  List categories = [];
  String selCat = 'all';
  bool loading = true;

  String get dnsVideo {
    var d = widget.dnsUrl.trim();
    if (d.endsWith('/')) d = d.substring(0, d.length - 1);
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

  @override void initState() {
    super.initState();
    _loadTab('live');
  }

  Future<void> _loadTab(String t) async {
    setState(() {
      tab = t;
      loading = true;
      selCat = 'all';
    });
    try {
      String action = 'get_live_streams';
      String catAction = 'get_live_categories';
      if (t == 'vod') {
        action = 'get_vod_streams';
        catAction = 'get_vod_categories';
      } else if (t == 'series') {
        action = 'get_series';
        catAction = 'get_series_categories';
      }
      final catRes = await http
          .get(Uri.parse('$dnsApi/player_api.php?username=${widget.username}&password=${widget.password}&action=$catAction'))
          .timeout(const Duration(seconds: 15));
      final itemRes = await http
          .get(Uri.parse('$dnsApi/player_api.php?username=${widget.username}&password=${widget.password}&action=$action'))
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      setState(() {
        try {
          categories = jsonDecode(catRes.body) is List ? jsonDecode(catRes.body) : [];
        } catch (_) {
          categories = [];
        }
        try {
          allItems = jsonDecode(itemRes.body) is List ? jsonDecode(itemRes.body) : [];
        } catch (_) {
          allItems = [];
        }
        loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  List get filtered {
    if (selCat == 'all') return allItems;
    return allItems.where((e) => (e['category_id'] ?? '').toString() == selCat).toList();
  }

  String _streamUrl(dynamic item) {
    final id = item['stream_id'] ?? item['series_id'] ?? item['id'];
    if (tab == 'live') {
      return '$dnsVideo/live/${widget.username}/${widget.password}/$id.m3u8';
    }
    if (tab == 'vod') {
      return '$dnsVideo/movie/${widget.username}/${widget.password}/$id.mp4';
    }
    return '$dnsVideo/series/${widget.username}/${widget.password}/$id.mp4';
  }

  void _openPlayer(dynamic item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerPage(
          title: item['name'] ?? 'Canal',
          url: _streamUrl(item),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = filtered;
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Column(
        children: [
          Container(
            color: const Color(0xFFFFD700),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                const Text('TvAllStream', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                const Spacer(),
                Text('BUILD 176 - ${widget.mac}', style: const TextStyle(color: Colors.black, fontSize: 9)),
                const SizedBox(width: 8),
                Text('Exp ${widget.expireDate}', style: const TextStyle(color: Colors.black, fontSize: 9)),
              ],
            ),
          ),
          Container(
            color: const Color(0xFF1A1A1A),
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                _tabBtn('live', 'LIVE ${tab == 'live' ? '(${allItems.length})' : ''}'),
                _tabBtn('vod', 'FILMES'),
                _tabBtn('series', 'SERIES'),
                const Spacer(),
                Text('API $dnsApi', style: const TextStyle(color: Colors.grey, fontSize: 8)),
              ],
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _catChip('all', 'TODAS'),
                ...categories.map((c) => _catChip(c['category_id'].toString(), (c['category_name'] ?? '').toString())),
              ],
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFFFFD700)))
                : items.isEmpty
                    ? const Center(child: Text('Sem conteudo', style: TextStyle(color: Colors.white)))
                    : GridView.builder(
                        padding: const EdgeInsets.all(10),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 6,
                          childAspectRatio: 0.78,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                        itemCount: items.length,
                        itemBuilder: (ctx, i) {
                          final it = items[i];
                          final icon = (it['stream_icon'] ?? it['cover'] ?? '').toString();
                          final hasIcon = icon.isNotEmpty && icon.startsWith('http') && !icon.toLowerCase().contains('lux');
                          return Focus(
                            autofocus: i == 0,
                            onKeyEvent: (n, ev) {
                              if (ev is KeyDownEvent && ev.logicalKey == LogicalKeyboardKey.select) {
                                _openPlayer(it);
                                return KeyEventResult.handled;
                              }
                              return KeyEventResult.ignored;
                            },
                            child: InkWell(
                              onTap: () => _openPlayer(it),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1E1E1E),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: i == 0 ? const Color(0xFFFFD700) : Colors.white12,
                                    width: i == 0 ? 2 : 1,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                                        child: hasIcon
                                            ? Image.network(
                                                icon,
                                                fit: BoxFit.cover,
                                                width: double.infinity,
                                                errorBuilder: (_, __, ___) => _fallback(it),
                                              )
                                            : _fallback(it),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Text(
                                        it['name'] ?? '',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(color: Colors.white, fontSize: 10),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _fallback(dynamic it) {
    final name = (it['name'] ?? '?').toString();
    final letter = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';
    return Container(
      color: const Color(0xFF2A2A2A),
      child: Center(
        child: Text(
          letter,
          style: const TextStyle(color: Color(0xFFFFD700), fontSize: 26, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _tabBtn(String id, String label) {
    final sel = tab == id;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: sel ? const Color(0xFFFFD700) : Colors.grey[800],
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        ),
        onPressed: () => _loadTab(id),
        child: Text(
          label,
          style: TextStyle(color: sel ? Colors.black : Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
        ),
      ),
    );
  }

  Widget _catChip(String id, String label) {
    final sel = selCat == id;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: ChoiceChip(
        label: Text(label, style: TextStyle(color: sel ? Colors.black : Colors.white, fontSize: 11)),
        selected: sel,
        selectedColor: const Color(0xFFFFD700),
        backgroundColor: const Color(0xFF2A2A2A),
        onSelected: (_) => setState(() => selCat = id),
      ),
    );
  }
}

class PlayerPage extends StatefulWidget {
  final String title;
  final String url;
  const PlayerPage({super.key, required this.title, required this.url});
  @override State<PlayerPage> createState() => _PlayerState();
}

class _PlayerState extends State<PlayerPage> {
  VideoPlayerController? ctrl;
  String? err;
  bool ready = false;

  @override void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final c = VideoPlayerController.networkUrl(
        Uri.parse(widget.url),
        httpHeaders: {'User-Agent': 'VLC/3.0'},
      );
      await c.initialize().timeout(const Duration(seconds: 15));
      await c.play();
      if (mounted) {
        setState(() {
          ctrl = c;
          ready = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => err = e.toString());
      }
    }
  }

  @override void dispose() {
    ctrl?.dispose();
    super.dispose();
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(widget.title, style: const TextStyle(color: Colors.white, fontSize: 14)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Center(
        child: err != null
            ? Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error, color: Colors.red, size: 48),
                    const SizedBox(height: 8),
                    Text(err!, style: const TextStyle(color: Colors.grey, fontSize: 11), textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    SelectableText(widget.url, style: const TextStyle(color: Colors.yellow, fontSize: 10)),
                    const SizedBox(height: 16),
                    ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('VOLTAR')),
                  ],
                ),
              )
            : !ready
                ? const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(color: Color(0xFFFFD700)),
                      SizedBox(height: 10),
                      Text('A carregar video...', style: TextStyle(color: Colors.white)),
                    ],
                  )
                : AspectRatio(
                    aspectRatio: ctrl!.value.aspectRatio == 0 ? 16 / 9 : ctrl!.value.aspectRatio,
                    child: VideoPlayer(ctrl!),
                  ),
      ),
    );
  }
}
