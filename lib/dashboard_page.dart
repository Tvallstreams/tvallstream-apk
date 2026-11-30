import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'player_page.dart';

// BUILD 150 - VERDE GARANTIDO - LOGOS + REMOTE PLAY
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
  String selectedCatId = 'all';
  String selectedCatName = 'Todos';
  String mode = 'LIVE';
  int focCat = 0;
  int focCh = 0;
  bool onCat = true;
  String lastKey = 'SETA DIREITA para entrar nos canais';
  final FocusNode mainFocus = FocusNode();
  List<dynamic> liveCats = [];
  List<dynamic> liveStreams = [];
  List<dynamic> vodCats = [];
  List<dynamic> vodStreams = [];
  List<dynamic> seriesCats = [];
  List<dynamic> seriesStreams = [];
  bool loading = true;
  String status = 'BUILD 150 - A carregar...';

  @override
  void initState() {
    super.initState();
    if (widget.initialFilter == 'MOVIES') mode = 'MOVIES';
    if (widget.initialFilter == 'SERIES') mode = 'SERIES';
    load();
  }

  String get base {
    var b = widget.dnsUrl.trim();
    if (b.endsWith('/')) b = b.substring(0, b.length - 1);
    return b;
  }

  Future<List<dynamic>> fetchList(String url) async {
    try {
      final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
      if (r.statusCode == 200) {
        final d = jsonDecode(r.body);
        if (d is List) return d;
      }
    } catch (_) {}
    return [];
  }

  Future<void> load() async {
    setState(() { loading = true; });
    final lc = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_live_categories');
    final ls = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_live_streams');
    if (!mounted) return;
    setState(() {
      liveCats = lc; liveStreams = ls;
      loading = false;
      status = 'BUILD 150 - ${ls.length} Live - OK';
      if (lc.isNotEmpty) {
        selectedCatId = lc[0]['category_id'].toString();
        selectedCatName = lc[0]['category_name'].toString();
      }
    });
    mainFocus.requestFocus();
    // Carrega resto em fundo
    fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_vod_categories').then((v) { if (mounted) setState(() { vodCats = v; }); });
    fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_vod_streams').then((v) { if (mounted) setState(() { vodStreams = v; status = 'BUILD 150 - ${liveStreams.length} Live - ${v.length} Filmes'; }); });
    fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_series_categories').then((v) { if (mounted) setState(() { seriesCats = v; }); });
    fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_series').then((v) { if (mounted) setState(() { seriesStreams = v; status = 'BUILD 150 - ${liveStreams.length} Live - ${vodStreams.length} Filmes - ${v.length} Series - ${widget.macAddress}'; }); });
  }

  List<dynamic> get cats => mode == 'LIVE' ? liveCats : mode == 'MOVIES' ? vodCats : seriesCats;
  List<dynamic> get items {
    final all = mode == 'LIVE' ? liveStreams : mode == 'MOVIES' ? vodStreams : seriesStreams;
    if (selectedCatId == 'all') return all;
    return all.where((e) => e['category_id'].toString() == selectedCatId).toList();
  }

  void play(int idx) {
    if (idx < 0 || idx >= items.length) return;
    final ch = items[idx];
    final id = ch['stream_id'].toString();
    final name = ch['name']?.toString() ?? ch['title']?.toString() ?? 'Canal';
    String url;
    if (mode == 'LIVE') url = '$base/live/${widget.username}/${widget.password}/$id.m3u8';
    else if (mode == 'MOVIES') url = '$base/movie/${widget.username}/${widget.password}/$id.${ch['container_extension'] ?? 'mp4'}';
    else return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPage(streamUrl: url, channelName: name, macAddress: widget.macAddress)));
  }

  KeyEventResult handleKeys(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final k = event.logicalKey;
    bool up = k == LogicalKeyboardKey.arrowUp;
    bool down = k == LogicalKeyboardKey.arrowDown;
    bool left = k == LogicalKeyboardKey.arrowLeft;
    bool right = k == LogicalKeyboardKey.arrowRight;
    bool ok = k == LogicalKeyboardKey.select || k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.gameButtonA || k == LogicalKeyboardKey.gameButton1 || k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.numpadEnter;
    bool back = k == LogicalKeyboardKey.goBack || k == LogicalKeyboardKey.escape;

    setState(() => lastKey = 'Tecla: ${k.keyLabel} | ${onCat ? "CAT" : "CHAN"}');

    if (onCat) {
      if (down) { if (cats.isNotEmpty) setState(() => focCat = (focCat + 1) % cats.length); return KeyEventResult.handled; }
      if (up) { if (cats.isNotEmpty) setState(() => focCat = (focCat - 1 + cats.length) % cats.length); return KeyEventResult.handled; }
      if (right || ok) {
        if (cats.isNotEmpty) {
          setState(() {
            selectedCatId = cats[focCat]['category_id'].toString();
            selectedCatName = cats[focCat]['category_name'].toString();
            onCat = false;
            focCh = 0;
            lastKey = 'ENTROU CANAIS - OK=PLAY';
          });
        }
        return KeyEventResult.handled;
      }
    } else {
      if (down) { if (focCh + 4 < items.length) setState(() => focCh += 4); return KeyEventResult.handled; }
      if (up) { if (focCh - 4 >= 0) setState(() => focCh -= 4); return KeyEventResult.handled; }
      if (right) { if ((focCh + 1) % 4 != 0 && focCh + 1 < items.length) setState(() => focCh++); return KeyEventResult.handled; }
      if (left) { if (focCh % 4 == 0) { setState(() { onCat = true; lastKey = 'VOLTOU CAT'; }); } else { setState(() => focCh--); } return KeyEventResult.handled; }
      if (ok) { play(focCh); return KeyEventResult.handled; }
      if (back) { setState(() { onCat = true; }); return KeyEventResult.handled; }
      // Qualquer outra tecla = PLAY (garante comando Xiaomi)
      play(focCh);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() { mainFocus.dispose(); super.dispose(); }

  Widget logoBox(String icon, String name, bool focused) {
    if (icon.isNotEmpty && icon.startsWith('http')) {
      return Container(width: 68, height: 38, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(5)), child: ClipRRect(borderRadius: BorderRadius.circular(5), child: Image.network(icon, fit: BoxFit.contain, errorBuilder: (c,e,s) => fallback(name, focused))));
    }
    return fallback(name, focused);
  }

  Widget fallback(String name, bool focused) {
    String t = name.replaceAll(RegExp(r'PRIME:|RAW|:\s*', caseSensitive: false), '').trim();
    String ini = t.isNotEmpty ? t[0].toUpperCase() : '?';
    if (t.split(' ').length > 1) ini = t.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join().toUpperCase();
    return Container(width: 68, height: 38, decoration: BoxDecoration(color: focused ? Colors.black : const Color(0xFFC5A000), borderRadius: BorderRadius.circular(5)), child: Center(child: Text(ini, style: TextStyle(color: focused ? const Color(0xFFFFD700) : Colors.black, fontWeight: FontWeight.w900, fontSize: 13))));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Focus(focusNode: mainFocus, autofocus: true, onKeyEvent: handleKeys, child: Column(children: [
        Container(color: const Color(0xFF1A1A1A), padding: const EdgeInsets.all(8), child: Row(children: [Expanded(child: Text('${widget.macAddress} • BUILD 150 • $mode', style: const TextStyle(color: Colors.white54, fontSize: 9))), GestureDetector(onTap: () => setState(() { mode = 'LIVE'; focCat = 0; focCh = 0; onCat = true; }), child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: mode == 'LIVE' ? const Color(0xFFC5A000) : Colors.white12, borderRadius: BorderRadius.circular(3)), child: Text('LIVE', style: TextStyle(color: mode == 'LIVE' ? Colors.black : Colors.white, fontSize: 9, fontWeight: FontWeight.bold)))), const SizedBox(width: 6), GestureDetector(onTap: () => setState(() { mode = 'MOVIES'; focCat = 0; focCh = 0; onCat = true; }), child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: mode == 'MOVIES' ? const Color(0xFFC5A000) : Colors.white12, borderRadius: BorderRadius.circular(3)), child: Text('MOVIES', style: TextStyle(color: mode == 'MOVIES' ? Colors.black : Colors.white, fontSize: 9, fontWeight: FontWeight.bold)))), const SizedBox(width: 6), GestureDetector(onTap: () => setState(() { mode = 'SERIES'; focCat = 0; focCh = 0; onCat = true; }), child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: mode == 'SERIES' ? const Color(0xFFC5A000) : Colors.white12, borderRadius: BorderRadius.circular(3)), child: Text('SERIES', style: TextStyle(color: mode == 'SERIES' ? Colors.black : Colors.white, fontSize: 9, fontWeight: FontWeight.bold))))])),
        Container(width: double.infinity, color: const Color(0xFFC5A000), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), child: Text('$status | $lastKey', style: const TextStyle(color: Colors.black, fontSize: 9, fontWeight: FontWeight.bold))),
        if (loading) const Expanded(child: Center(child: CircularProgressIndicator(color: Color(0xFFC5A000))))
        else Expanded(child: Row(children: [
          Container(width: 230, color: const Color(0xFF111111), child: ListView.builder(itemCount: cats.length, itemBuilder: (ctx,i) {
            final id = cats[i]['category_id'].toString();
            final name = cats[i]['category_name'].toString();
            final sel = id == selectedCatId;
            final foc = i == focCat && onCat;
            return Container(margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 1), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9), decoration: BoxDecoration(color: foc ? const Color(0xFFFFD700) : (sel ? const Color(0xFFC5A000) : Colors.transparent), borderRadius: BorderRadius.circular(4), border: Border.all(color: foc ? Colors.white : Colors.transparent, width: foc ? 2.5 : 0)), child: Text(name, style: TextStyle(color: (foc||sel) ? Colors.black : Colors.white, fontSize: 11, fontWeight: foc ? FontWeight.bold : FontWeight.normal), maxLines: 1, overflow: TextOverflow.ellipsis));
          })),
          Expanded(child: Padding(padding: const EdgeInsets.all(8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$selectedCatName - ${items.length} canais - ${onCat ? "SETA DIREITA=ENTRAR" : "OK=PLAY | ESQ=VOLTAR"}', style: TextStyle(color: onCat ? Colors.white54 : Colors.greenAccent, fontSize: 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Expanded(child: GridView.builder(gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, childAspectRatio: 1.35, crossAxisSpacing: 6, mainAxisSpacing: 6), itemCount: items.length, itemBuilder: (ctx,i) {
              final name = items[i]['name']?.toString() ?? items[i]['title']?.toString() ?? 'Canal';
              final icon = items[i]['stream_icon']?.toString() ?? items[i]['cover']?.toString() ?? '';
              final foc = i == focCh && !onCat;
              return Container(padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: foc ? const Color(0xFFFFD700) : const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(6), border: Border.all(color: foc ? Colors.white : Colors.white10, width: foc ? 3 : 1)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [logoBox(icon, name, foc), const SizedBox(height: 5), Text(name, style: TextStyle(color: foc ? Colors.black : Colors.white, fontSize: foc ? 8 : 7, fontWeight: foc ? FontWeight.bold : FontWeight.normal), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis)]));
            }))
          ]))
        ]))
      ]))),
    );
  }
}
