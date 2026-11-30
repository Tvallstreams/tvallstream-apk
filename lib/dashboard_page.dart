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
  bool onCategories = true;
  final FocusNode mainFocus = FocusNode();
  List<Map<String, dynamic>> liveCats = [];
  List<Map<String, dynamic>> liveStreams = [];
  List<Map<String, dynamic>> vodCats = [];
  List<Map<String, dynamic>> vodStreams = [];
  List<Map<String, dynamic>> seriesCats = [];
  List<Map<String, dynamic>> seriesStreams = [];
  bool loading = true;
  String status = '';

  @override
  void initState() {
    super.initState();
    if (widget.initialFilter == 'MOVIES') currentMode = 'MOVIES';
    else if (widget.initialFilter == 'SERIES') currentMode = 'SERIES';
    _loadReal();
    WidgetsBinding.instance.addPostFrameCallback((_) => mainFocus.requestFocus());
  }

  String get base {
    String b = widget.dnsUrl.trim();
    if (b.endsWith('/')) b = b.substring(0, b.length - 1);
    return b;
  }

  Future<void> _loadReal() async {
    setState(() { loading = true; });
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
      status = '${ls.length} Live • ${vs.length} Filmes • ${ss.length} Séries • ${widget.macAddress}';
      final cats = currentMode == 'LIVE' ? lc : currentMode == 'MOVIES' ? vc : sc;
      if (cats.isNotEmpty) {
        selectedCategoryId = cats[0]['category_id']?.toString() ?? 'all';
        selectedCategoryName = cats[0]['category_name']?.toString() ?? currentMode;
      }
      onCategories = true;
      focusedCat = 0;
      focusedCh = 0;
    });
    Future.delayed(const Duration(milliseconds: 200), () { if (mounted) mainFocus.requestFocus(); });
  }

  List<Map<String, dynamic>> get cats => currentMode == 'LIVE' ? liveCats : currentMode == 'MOVIES' ? vodCats : seriesCats;
  List<Map<String, dynamic>> get items {
    final all = currentMode == 'LIVE' ? liveStreams : currentMode == 'MOVIES' ? vodStreams : seriesStreams;
    if (selectedCategoryId == 'all') return all;
    return all.where((e) => (e['category_id']?.toString() ?? '') == selectedCategoryId).toList();
  }

  void _play(int idx) {
    if (idx < 0 || idx >= items.length) return;
    final ch = items[idx];
    final id = ch['stream_id']?.toString() ?? '';
    final name = ch['name']?.toString() ?? ch['title']?.toString() ?? 'Canal';
    String url = '';
    if (currentMode == 'LIVE') url = '$base/live/${widget.username}/${widget.password}/$id.m3u8';
    else if (currentMode == 'MOVIES') url = '$base/movie/${widget.username}/${widget.password}/$id.${ch['container_extension']?.toString() ?? 'mp4'}';
    else { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Série $name - em breve'))); return; }
    Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPage(streamUrl: url, channelName: name, macAddress: widget.macAddress)));
  }

  KeyEventResult _handleKeys(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    
    // OK - Select, Enter, GameButtonA (centro do comando Xiaomi), Space, Numpad Enter
    bool isOk = event.logicalKey == LogicalKeyboardKey.select ||
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.gameButtonA ||
        event.logicalKey == LogicalKeyboardKey.gameButton1 ||
        event.logicalKey == LogicalKeyboardKey.space ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter ||
        event.logicalKey.keyId == 0x100000091; // DPAD_CENTER em alguns Xiaomi

    bool isUp = event.logicalKey == LogicalKeyboardKey.arrowUp;
    bool isDown = event.logicalKey == LogicalKeyboardKey.arrowDown;
    bool isLeft = event.logicalKey == LogicalKeyboardKey.arrowLeft;
    bool isRight = event.logicalKey == LogicalKeyboardKey.arrowRight;
    bool isBack = event.logicalKey == LogicalKeyboardKey.goBack || event.logicalKey == LogicalKeyboardKey.escape || event.logicalKey == LogicalKeyboardKey.browserBack;

    if (onCategories) {
      if (isDown) {
        setState(() => focusedCat = (focusedCat + 1) % cats.length);
        return KeyEventResult.handled;
      }
      if (isUp) {
        setState(() => focusedCat = (focusedCat - 1 + cats.length) % cats.length);
        return KeyEventResult.handled;
      }
      if (isRight || isOk) {
        // Entra na categoria e vai para canais
        if (cats.isNotEmpty) {
          final id = cats[focusedCat]['category_id']?.toString() ?? 'all';
          final name = cats[focusedCat]['category_name']?.toString() ?? 'Todos';
          setState(() {
            selectedCategoryId = id;
            selectedCategoryName = name;
            onCategories = false;
            focusedCh = 0;
          });
        }
        return KeyEventResult.handled;
      }
    } else {
      // Nos canais - grid 4 colunas
      if (isDown) {
        setState(() => focusedCh = (focusedCh + 4 < items.length) ? focusedCh + 4 : focusedCh);
        return KeyEventResult.handled;
      }
      if (isUp) {
        setState(() => focusedCh = (focusedCh - 4 >= 0) ? focusedCh - 4 : focusedCh);
        return KeyEventResult.handled;
      }
      if (isRight) {
        if ((focusedCh + 1) % 4 != 0 && focusedCh + 1 < items.length) {
          setState(() => focusedCh++);
        }
        return KeyEventResult.handled;
      }
      if (isLeft) {
        if (focusedCh % 4 == 0) {
          // Volta para categorias
          setState(() => onCategories = true);
        } else {
          setState(() => focusedCh--);
        }
        return KeyEventResult.handled;
      }
      if (isOk) {
        _play(focusedCh);
        return KeyEventResult.handled;
      }
      if (isBack) {
        setState(() => onCategories = true);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  void _switchMode(String mode) {
    setState(() {
      currentMode = mode;
      focusedCat = 0;
      focusedCh = 0;
      onCategories = true;
      final c = mode == 'LIVE' ? liveCats : mode == 'MOVIES' ? vodCats : seriesCats;
      if (c.isNotEmpty) {
        selectedCategoryId = c[0]['category_id']?.toString() ?? 'all';
        selectedCategoryName = c[0]['category_name']?.toString() ?? mode;
      }
    });
  }

  @override
  void dispose() { mainFocus.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Focus(
        focusNode: mainFocus,
        autofocus: true,
        onKeyEvent: _handleKeys,
        child: Column(children: [
          Container(color: const Color(0xFF1A1A1A), padding: const EdgeInsets.all(8), child: Row(children: [Expanded(child: Text('${widget.macAddress} • $currentMode • ${onCategories ? "CATEGORIAS" : "CANAIS"} • Use setas + OK', style: const TextStyle(color: Colors.white54, fontSize: 9))), _btn('LIVE', currentMode == 'LIVE'), const SizedBox(width: 6), _btn('MOVIES', currentMode == 'MOVIES'), const SizedBox(width: 6), _btn('SERIES', currentMode == 'SERIES')])),
          Container(width: double.infinity, color: onCategories ? const Color(0xFFFFD700).withOpacity(0.15) : Colors.green.withOpacity(0.12), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), child: Text(status + (onCategories ? ' • SETA DIREITA = Entrar nos canais' : ' • SETA ESQUERDA = Voltar categorias • OK = Reproduzir'), style: const TextStyle(color: Colors.white70, fontSize: 8))),
          if (loading) const Expanded(child: Center(child: CircularProgressIndicator(color: Color(0xFFC5A000))))
          else Expanded(child: Row(children: [
            Container(
              width: 230,
              color: const Color(0xFF111111),
              child: ListView.builder(
                itemCount: cats.length,
                itemBuilder: (ctx, i) {
                  final id = cats[i]['category_id']?.toString() ?? 'all';
                  final name = cats[i]['category_name']?.toString() ?? 'Sem nome';
                  final sel = id == selectedCategoryId;
                  final foc = i == focusedCat && onCategories;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: foc ? const Color(0xFFFFD700) : (sel ? const Color(0xFFC5A000) : Colors.transparent),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: foc ? Colors.white : Colors.transparent, width: foc ? 2.5 : 0),
                    ),
                    child: Text(name, style: TextStyle(color: (foc || sel) ? Colors.black : Colors.white, fontSize: 11, fontWeight: foc ? FontWeight.bold : FontWeight.normal), maxLines: 1, overflow: TextOverflow.ellipsis),
                  );
                },
              ),
            ),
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
                        final name = items[i]['name']?.toString() ?? items[i]['title']?.toString() ?? 'Sem nome';
                        final foc = i == focusedCh && !onCategories;
                        return Container(
                          decoration: BoxDecoration(
                            color: foc ? const Color(0xFFFFD700) : const Color(0xFF1E1E1E),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: foc ? Colors.white : Colors.white10, width: foc ? 3 : 1),
                            boxShadow: foc ? [BoxShadow(color: const Color(0xFFFFD700).withOpacity(0.6), blurRadius: 12)] : [],
                          ),
                          child: Center(child: Padding(padding: const EdgeInsets.all(4), child: Text(name, style: TextStyle(color: foc ? Colors.black : Colors.white, fontSize: foc ? 9 : 8, fontWeight: foc ? FontWeight.bold : FontWeight.normal), textAlign: TextAlign.center, maxLines: 2))),
                        );
                      },
                    ),
                  ),
                ]),
              ),
            ),
          ]))
        ]),
      ),
    );
  }

  Widget _btn(String mode, bool active) => GestureDetector(onTap: () => _switchMode(mode), child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: active ? const Color(0xFFC5A000) : Colors.white12, borderRadius: BorderRadius.circular(3)), child: Text(mode, style: TextStyle(color: active ? Colors.black : Colors.white, fontSize: 9, fontWeight: FontWeight.bold))));
}
