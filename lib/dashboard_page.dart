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
  bool focusOnCategories = true; // true = categorias, false = canais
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
    for (int i = 0; i < 100; i++) catNodes.add(FocusNode());
    for (int i = 0; i < 500; i++) chNodes.add(FocusNode());
    _loadReal();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (catNodes.isNotEmpty) catNodes[0].requestFocus();
    });
  }

  String get base {
    String b = widget.dnsUrl.trim();
    if (b.endsWith('/')) b = b.substring(0, b.length - 1);
    return b;
  }

  Future<void> _loadReal() async {
    setState(() { loading = true; status = 'A carregar REAIS de $base'; });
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
      status = '${ls.length} Live • ${vs.length} Filmes • ${ss.length} Séries • ID ${widget.macAddress}';
      final cats = currentMode == 'LIVE' ? lc : currentMode == 'MOVIES' ? vc : sc;
      if (cats.isNotEmpty) {
        selectedCategoryId = cats[0]['category_id']?.toString() ?? 'all';
        selectedCategoryName = cats[0]['category_name']?.toString() ?? currentMode;
      }
      // Foco inicial na primeira categoria para comando funcionar
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted && catNodes.isNotEmpty) catNodes[0].requestFocus();
      });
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

  void _selectCategory(int i) {
    final id = cats[i]['category_id']?.toString() ?? 'all';
    final name = cats[i]['category_name']?.toString() ?? 'Sem nome';
    setState(() {
      selectedCategoryId = id;
      selectedCategoryName = name;
      focusedCat = i;
      focusedCh = 0;
      focusOnCategories = false;
    });
    // Ao escolher categoria, vai para primeiro canal
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted && chNodes.isNotEmpty) chNodes[0].requestFocus();
    });
  }

  void _moveChannel(int delta) {
    if (items.isEmpty) return;
    int newIndex = focusedCh + delta;
    if (newIndex < 0) newIndex = 0;
    if (newIndex >= items.length) newIndex = items.length - 1;
    setState(() => focusedCh = newIndex);
    if (chNodes.isNotEmpty && newIndex < chNodes.length) chNodes[newIndex].requestFocus();
  }

  @override
  void dispose() { for (var n in catNodes) n.dispose(); for (var n in chNodes) n.dispose(); super.dispose(); }

  void _switchMode(String mode) {
    setState(() {
      currentMode = mode;
      focusedCat = 0;
      focusedCh = 0;
      focusOnCategories = true;
      final c = mode == 'LIVE' ? liveCats : mode == 'MOVIES' ? vodCats : seriesCats;
      if (c.isNotEmpty) {
        selectedCategoryId = c[0]['category_id']?.toString() ?? 'all';
        selectedCategoryName = c[0]['category_name']?.toString() ?? mode;
      }
    });
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted && catNodes.isNotEmpty) catNodes[0].requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Column(children: [
        Container(color: const Color(0xFF1A1A1A), padding: const EdgeInsets.all(8), child: Row(children: [Expanded(child: Text('${widget.macAddress} • LIVE', style: const TextStyle(color: Colors.white70, fontSize: 10))), _modeBtn('LIVE', currentMode == 'LIVE'), const SizedBox(width: 6), _modeBtn('MOVIES', currentMode == 'MOVIES'), const SizedBox(width: 6), _modeBtn('SERIES', currentMode == 'SERIES')])),
        Container(width: double.infinity, color: Colors.green.withOpacity(0.12), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), child: Row(children: [Expanded(child: Text(status, style: const TextStyle(color: Colors.white70, fontSize: 9))), Text(focusOnCategories ? '← → Categorias | OK = Entrar' : 'Setas = Navegar | OK = Reproduzir | ← Voltar', style: const TextStyle(color: Color(0xFFC5A000), fontSize: 8))])),
        if (loading) const Expanded(child: Center(child: CircularProgressIndicator(color: Color(0xFFC5A000))))
        else Expanded(child: Row(children: [
          // CATEGORIAS - esquerda
          Container(
            width: 230,
            color: const Color(0xFF111111),
            child: ListView.builder(
              itemCount: cats.length,
              itemBuilder: (ctx, i) {
                final id = cats[i]['category_id']?.toString() ?? 'all';
                final name = cats[i]['category_name']?.toString() ?? 'Sem nome';
                final sel = id == selectedCategoryId;
                final foc = focusedCat == i && focusOnCategories;
                return Focus(
                  focusNode: catNodes[i],
                  autofocus: i == 0,
                  onFocusChange: (has) { if (has) setState(() { focusedCat = i; focusOnCategories = true; }); },
                  onKeyEvent: (node, event) {
                    if (event is KeyDownEvent) {
                      // Seta Baixo / Cima = navegar categorias
                      if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
                        int next = (i + 1) % cats.length;
                        setState(() => focusedCat = next);
                        catNodes[next].requestFocus();
                        return KeyEventResult.handled;
                      }
                      if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
                        int prev = (i - 1 + cats.length) % cats.length;
                        setState(() => focusedCat = prev);
                        catNodes[prev].requestFocus();
                        return KeyEventResult.handled;
                      }
                      // Seta Direita = ir para canais
                      if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
                        setState(() { focusOnCategories = false; focusedCh = 0; });
                        if (chNodes.isNotEmpty) chNodes[0].requestFocus();
                        return KeyEventResult.handled;
                      }
                      // OK / ENTER / GameButtonA = selecionar categoria e ir para canais
                      if (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA || event.logicalKey == LogicalKeyboardKey.space) {
                        _selectCategory(i);
                        return KeyEventResult.handled;
                      }
                    }
                    return KeyEventResult.ignored;
                  },
                  child: GestureDetector(
                    onTap: () => _selectCategory(i),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: sel ? const Color(0xFFC5A000) : (foc ? const Color(0xFFFFD700).withOpacity(0.2) : Colors.transparent),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: foc ? const Color(0xFFFFD700) : (sel ? const Color(0xFFC5A000) : Colors.transparent), width: foc ? 2 : 1),
                      ),
                      child: Text(name, style: TextStyle(color: sel ? Colors.black : Colors.white, fontSize: 11, fontWeight: sel ? FontWeight.bold : FontWeight.normal), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                );
              },
            ),
          ),
          // CANAIS - direita
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$selectedCategoryName - ${items.length} canais', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Expanded(
                  child: GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, childAspectRatio: 1.9, crossAxisSpacing: 6, mainAxisSpacing: 6),
                    itemCount: items.length,
                    itemBuilder: (ctx, i) {
                      final it = items[i];
                      final name = it['name']?.toString() ?? it['title']?.toString() ?? 'Sem nome';
                      final foc = focusedCh == i && !focusOnCategories;
                      final icon = it['stream_icon']?.toString() ?? it['cover']?.toString() ?? '';
                      return Focus(
                        focusNode: chNodes[i],
                        autofocus: i == 0 && !focusOnCategories,
                        onFocusChange: (has) { if (has) setState(() { focusedCh = i; focusOnCategories = false; }); },
                        onKeyEvent: (node, event) {
                          if (event is KeyDownEvent) {
                            // Grid 4 colunas
                            if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
                              if ((i + 1) % 4 == 0) {
                                // Ultima coluna - fica
                                return KeyEventResult.handled;
                              }
                              _moveChannel(1);
                              return KeyEventResult.handled;
                            }
                            if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
                              if (i % 4 == 0) {
                                // Primeira coluna - volta para categorias
                                setState(() => focusOnCategories = true);
                                if (catNodes.isNotEmpty) catNodes[focusedCat].requestFocus();
                                return KeyEventResult.handled;
                              }
                              _moveChannel(-1);
                              return KeyEventResult.handled;
                            }
                            if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
                              _moveChannel(4);
                              return KeyEventResult.handled;
                            }
                            if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
                              _moveChannel(-4);
                              return KeyEventResult.handled;
                            }
                            // OK = Reproduzir canal
                            if (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA || event.logicalKey == LogicalKeyboardKey.space) {
                              _play(it);
                              return KeyEventResult.handled;
                            }
                            // Voltar
                            if (event.logicalKey == LogicalKeyboardKey.goBack || event.logicalKey == LogicalKeyboardKey.escape) {
                              setState(() => focusOnCategories = true);
                              if (catNodes.isNotEmpty) catNodes[focusedCat].requestFocus();
                              return KeyEventResult.handled;
                            }
                          }
                          return KeyEventResult.ignored;
                        },
                        child: GestureDetector(
                          onTap: () => _play(it),
                          child: Container(
                            decoration: BoxDecoration(
                              color: foc ? const Color(0xFFFFD700) : const Color(0xFF1E1E1E),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: foc ? Colors.white : Colors.white10, width: foc ? 2.5 : 1),
                              boxShadow: foc ? [BoxShadow(color: const Color(0xFFFFD700).withOpacity(0.4), blurRadius: 10)] : [],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (icon.isNotEmpty) Image.network(icon, width: 28, height: 28, errorBuilder: (c,e,s) => Icon(Icons.tv, color: foc ? Colors.black : Colors.white70, size: 22)),
                                if (icon.isEmpty) Icon(Icons.tv, color: foc ? Colors.black : Colors.white70, size: 22),
                                const SizedBox(height: 3),
                                Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(name, style: TextStyle(color: foc ? Colors.black : Colors.white, fontSize: 9, fontWeight: foc ? FontWeight.bold : FontWeight.normal), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis)),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ]),
            ),
          ),
        ]))
      ]),
    );
  }

  Widget _modeBtn(String mode, bool active) => GestureDetector(onTap: () => _switchMode(mode), child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: active ? const Color(0xFFC5A000) : Colors.white12, borderRadius: BorderRadius.circular(3)), child: Text(mode, style: TextStyle(color: active ? Colors.black : Colors.white, fontSize: 9, fontWeight: FontWeight.bold))));
}
