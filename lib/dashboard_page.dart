import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'player_page_real.dart';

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
    else currentMode = 'LIVE';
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
    setState(() { loading = true; status = 'A carregar canais REAIS de ${base} - ${widget.username} - ID ${widget.macAddress}'; });
    List<Map<String, dynamic>> lc = [];
    List<Map<String, dynamic>> ls = [];
    List<Map<String, dynamic>> vc = [];
    List<Map<String, dynamic>> vs = [];
    List<Map<String, dynamic>> sc = [];
    List<Map<String, dynamic>> ss = [];

    Future<List<Map<String, dynamic>>> fetchList(String url) async {
      try {
        final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 12));
        if (r.statusCode == 200) {
          dynamic d = jsonDecode(r.body);
          if (d is List) return d.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      } catch (_) {}
      return [];
    }

    lc = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_live_categories');
    ls = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_live_streams');
    vc = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_vod_categories');
    vs = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_vod_streams');
    sc = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_series_categories');
    ss = await fetchList('$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_series');

    if (!mounted) return;
    setState(() {
      liveCats = lc;
      liveStreams = ls;
      vodCats = vc;
      vodStreams = vs;
      seriesCats = sc;
      seriesStreams = ss;
      loading = false;
      status = 'Lista REAL: ${ls.length} Live • ${vs.length} Filmes • ${ss.length} Séries • ${base} • ID ${widget.macAddress}';
      List<Map<String, dynamic>> cats = [];
      if (currentMode == 'LIVE') cats = lc;
      else if (currentMode == 'MOVIES') cats = vc;
      else cats = sc;
      if (cats.isNotEmpty) {
        selectedCategoryId = cats[0]['category_id']?.toString() ?? 'all';
        selectedCategoryName = cats[0]['category_name']?.toString() ?? currentMode;
      }
    });
  }

  List<Map<String, dynamic>> get cats {
    if (currentMode == 'LIVE') return liveCats;
    if (currentMode == 'MOVIES') return vodCats;
    return seriesCats;
  }

  List<Map<String, dynamic>> get items {
    List<Map<String, dynamic>> all = [];
    if (currentMode == 'LIVE') all = liveStreams;
    else if (currentMode == 'MOVIES') all = vodStreams;
    else all = seriesStreams;
    if (selectedCategoryId == 'all') return all;
    return all.where((e) => (e['category_id']?.toString() ?? '') == selectedCategoryId).toList();
  }

  void _playRealChannel(Map<String, dynamic> ch) {
    String streamId = ch['stream_id']?.toString() ?? ch['series_id']?.toString() ?? '';
    String name = ch['name']?.toString() ?? ch['title']?.toString() ?? 'Canal';
    String ext = 'm3u8';
    String url = '';
    if (currentMode == 'LIVE') {
      ext = 'm3u8';
      url = '$base/live/${widget.username}/${widget.password}/$streamId.$ext';
    } else if (currentMode == 'MOVIES') {
      ext = ch['container_extension']?.toString() ?? 'mp4';
      url = '$base/movie/${widget.username}/${widget.password}/$streamId.$ext';
    } else {
      // Series - precisa de episodios, por agora mostra info
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Série $name - Em breve lista de episódios - ID $streamId')));
      return;
    }

    Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPage(streamUrl: url, channelName: name, macAddress: widget.macAddress)));
  }

  @override
  void dispose() {
    for (var n in catNodes) n.dispose();
    for (var n in chNodes) n.dispose();
    super.dispose();
  }

  void _switchMode(String mode) {
    setState(() {
      currentMode = mode;
      focusedCat = 0;
      focusedCh = 0;
      List<Map<String, dynamic>> c = [];
      if (mode == 'LIVE') c = liveCats;
      else if (mode == 'MOVIES') c = vodCats;
      else c = seriesCats;
      if (c.isNotEmpty) {
        selectedCategoryId = c[0]['category_id']?.toString() ?? 'all';
        selectedCategoryName = c[0]['category_name']?.toString() ?? mode;
      } else {
        selectedCategoryId = 'all';
        selectedCategoryName = mode;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Column(
        children: [
          Container(
            color: const Color(0xFF1A1A1A),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Image.asset('assets/images/logo.png', width: 28, height: 28, errorBuilder: (c, e, s) => const Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 24)),
                const SizedBox(width: 8),
                Expanded(child: Text('ID ${widget.macAddress} • ${widget.username} • $currentMode', style: const TextStyle(color: Colors.white70, fontSize: 10))),
                _modeBtn('LIVE', currentMode == 'LIVE'),
                const SizedBox(width: 6),
                _modeBtn('MOVIES', currentMode == 'MOVIES'),
                const SizedBox(width: 6),
                _modeBtn('SERIES', currentMode == 'SERIES'),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            color: loading ? Colors.orange.withOpacity(0.2) : Colors.green.withOpacity(0.12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Row(children: [if (loading) const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFC5A000))), if (loading) const SizedBox(width: 6), Expanded(child: Text(status, style: const TextStyle(color: Colors.white70, fontSize: 9))), const SizedBox(width: 6), GestureDetector(onTap: _loadReal, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFC5A000), borderRadius: BorderRadius.circular(3)), child: const Text('Reload', style: TextStyle(color: Colors.black, fontSize: 9, fontWeight: FontWeight.bold))))]),
          ),
          if (loading) Expanded(child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const CircularProgressIndicator(color: Color(0xFFC5A000)), const SizedBox(height: 10), Text('A carregar canais REAIS para ID ${widget.macAddress}...', style: const TextStyle(color: Colors.white, fontSize: 12)), Text('De $base com ${widget.username}', style: const TextStyle(color: Colors.white54, fontSize: 10))])))
          else Expanded(child: Row(children: [
            Container(width: 210, color: const Color(0xFF111111), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Padding(padding: const EdgeInsets.all(8), child: Text('${currentMode} - ${cats.length} categorias', style: const TextStyle(color: Color(0xFFC5A000), fontSize: 9, fontWeight: FontWeight.bold))), Expanded(child: ListView.builder(itemCount: cats.length, itemBuilder: (ctx, i) {
              String id = cats[i]['category_id']?.toString() ?? 'all';
              String name = cats[i]['category_name']?.toString() ?? 'Sem nome';
              bool sel = id == selectedCategoryId;
              bool foc = focusedCat == i;
              return Focus(focusNode: catNodes[i], onFocusChange: (h) { if (h) setState(() => focusedCat = i); }, onKeyEvent: (n, e) { if (e is KeyDownEvent && (e.logicalKey == LogicalKeyboardKey.select || e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.gameButtonA)) { setState(() { selectedCategoryId = id; selectedCategoryName = name; focusedCh = 0; }); return KeyEventResult.handled; } return KeyEventResult.ignored; }, child: GestureDetector(onTap: () => setState(() { selectedCategoryId = id; selectedCategoryName = name; focusedCh = 0; }), child: Container(margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), decoration: BoxDecoration(color: sel ? const Color(0xFFC5A000) : (foc ? Colors.white24 : Colors.transparent), borderRadius: BorderRadius.circular(3), border: Border.all(color: foc ? Colors.white : Colors.transparent, width: 1)), child: Text(name, style: TextStyle(color: sel ? Colors.black : Colors.white, fontSize: 10, fontWeight: sel ? FontWeight.bold : FontWeight.normal), maxLines: 1, overflow: TextOverflow.ellipsis))));
            }))])) ,
            Expanded(child: Padding(padding: const EdgeInsets.all(8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$selectedCategoryName - ${items.length} canais REAIS - Clique para reproduzir', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              if (items.isEmpty) Expanded(child: Center(child: Text('Sem itens em $selectedCategoryName\nVerifica $base\nUsername: ${widget.username}\nID: ${widget.macAddress}', style: const TextStyle(color: Colors.white54, fontSize: 11), textAlign: TextAlign.center)))
              else Expanded(child: GridView.builder(gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, childAspectRatio: 1.8, crossAxisSpacing: 6, mainAxisSpacing: 6), itemCount: items.length, itemBuilder: (ctx, i) {
                Map<String, dynamic> it = items[i];
                String name = it['name']?.toString() ?? it['title']?.toString() ?? 'Sem nome';
                String icon = it['stream_icon']?.toString() ?? it['cover']?.toString() ?? '';
                bool foc = focusedCh == i;
                return Focus(focusNode: chNodes[i], onFocusChange: (h) { if (h) setState(() => focusedCh = i); }, onKeyEvent: (n, e) { if (e is KeyDownEvent && (e.logicalKey == LogicalKeyboardKey.select || e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.gameButtonA)) { _playRealChannel(it); return KeyEventResult.handled; } return KeyEventResult.ignored; }, child: GestureDetector(onTap: () => _playRealChannel(it), child: Container(decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(5), border: Border.all(color: foc ? const Color(0xFFC5A000) : Colors.white10, width: foc ? 1.5 : 1)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [if (icon.isNotEmpty) Image.network(icon, width: 28, height: 28, errorBuilder: (c, e, s) => Container(width: 24, height: 24, decoration: BoxDecoration(color: const Color(0xFFC5A000), borderRadius: BorderRadius.circular(12)), child: Center(child: Text(name.isNotEmpty ? name[0] : '?', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 10))))), if (icon.isEmpty) Container(width: 24, height: 24, decoration: BoxDecoration(color: const Color(0xFFC5A000), borderRadius: BorderRadius.circular(12)), child: Center(child: Text(name.isNotEmpty ? name[0] : '?', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 10)))), const SizedBox(height: 3), Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Text(name, style: const TextStyle(color: Colors.white, fontSize: 8), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis))]))));
              }))
            ])))
          ]))
        ],
      ),
    );
  }

  Widget _modeBtn(String mode, bool active) {
    return GestureDetector(onTap: () => _switchMode(mode), child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: active ? const Color(0xFFC5A000) : Colors.white12, borderRadius: BorderRadius.circular(3)), child: Text(mode, style: TextStyle(color: active ? Colors.black : Colors.white, fontSize: 9, fontWeight: FontWeight.bold))));
  }
}
