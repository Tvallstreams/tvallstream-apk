import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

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
  late String selectedCategoryId;
  String selectedCategoryName = 'A carregar...';
  int focusedCategory = 0;
  int focusedChannel = 0;
  final List<FocusNode> catNodes = [];
  final List<FocusNode> channelNodes = [];

  List<Map<String, dynamic>> liveCategories = [];
  List<Map<String, dynamic>> liveStreams = [];
  List<Map<String, dynamic>> vodStreams = [];
  List<Map<String, dynamic>> seriesStreams = [];
  List<Map<String, dynamic>> vodCategories = [];
  List<Map<String, dynamic>> seriesCategories = [];

  bool loading = true;
  String status = 'A ligar ao servidor...';
  String currentMode = 'LIVE'; // LIVE, MOVIES, SERIES

  @override
  void initState() {
    super.initState();
    if (widget.initialFilter == 'MOVIES') {
      currentMode = 'MOVIES';
    } else if (widget.initialFilter == 'SERIES') {
      currentMode = 'SERIES';
    } else {
      currentMode = 'LIVE';
    }
    selectedCategoryId = 'all';
    _loadRealPlaylist();
  }

  String get baseUrl {
    String b = widget.dnsUrl.trim();
    if (b.endsWith('/')) b = b.substring(0, b.length - 1);
    return b;
  }

  Future<void> _loadRealPlaylist() async {
    setState(() {
      loading = true;
      status = 'A carregar lista REAL de ${baseUrl} com ${widget.username}...';
    });

    try {
      // Xtream Codes API - Real playlist from your DNS that you gave to MAC
      // http://cf.tvallstream.net/player_api.php?username=appteste&password=ea2eac0aee&action=get_live_streams
      // http://cf.tvallstream.net/player_api.php?username=appteste&password=ea2eac0aee&action=get_vod_streams
      // http://cf.tvallstream.net/player_api.php?username=appteste&password=ea2eac0aee&action=get_series

      final liveCatUrl = '$baseUrl/player_api.php?username=${widget.username}&password=${widget.password}&action=get_live_categories';
      final liveUrl = '$baseUrl/player_api.php?username=${widget.username}&password=${widget.password}&action=get_live_streams';
      final vodCatUrl = '$baseUrl/player_api.php?username=${widget.username}&password=${widget.password}&action=get_vod_categories';
      final vodUrl = '$baseUrl/player_api.php?username=${widget.username}&password=${widget.password}&action=get_vod_streams';
      final seriesCatUrl = '$baseUrl/player_api.php?username=${widget.username}&password=${widget.password}&action=get_series_categories';
      final seriesUrl = '$baseUrl/player_api.php?username=${widget.username}&password=${widget.password}&action=get_series';

      List<Map<String, dynamic>> lc = [];
      List<Map<String, dynamic>> ls = [];
      List<Map<String, dynamic>> vc = [];
      List<Map<String, dynamic>> vs = [];
      List<Map<String, dynamic>> sc = [];
      List<Map<String, dynamic>> ss = [];

      try {
        final r1 = await http.get(Uri.parse(liveCatUrl)).timeout(const Duration(seconds: 10));
        if (r1.statusCode == 200) {
          dynamic d = jsonDecode(r1.body);
          if (d is List) lc = d.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      } catch (_) {}

      try {
        final r2 = await http.get(Uri.parse(liveUrl)).timeout(const Duration(seconds: 15));
        if (r2.statusCode == 200) {
          dynamic d = jsonDecode(r2.body);
          if (d is List) ls = d.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      } catch (_) {}

      try {
        final r3 = await http.get(Uri.parse(vodCatUrl)).timeout(const Duration(seconds: 8));
        if (r3.statusCode == 200) {
          dynamic d = jsonDecode(r3.body);
          if (d is List) vc = d.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      } catch (_) {}

      try {
        final r4 = await http.get(Uri.parse(vodUrl)).timeout(const Duration(seconds: 12));
        if (r4.statusCode == 200) {
          dynamic d = jsonDecode(r4.body);
          if (d is List) vs = d.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      } catch (_) {}

      try {
        final r5 = await http.get(Uri.parse(seriesCatUrl)).timeout(const Duration(seconds: 8));
        if (r5.statusCode == 200) {
          dynamic d = jsonDecode(r5.body);
          if (d is List) sc = d.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      } catch (_) {}

      try {
        final r6 = await http.get(Uri.parse(seriesUrl)).timeout(const Duration(seconds: 12));
        if (r6.statusCode == 200) {
          dynamic d = jsonDecode(r6.body);
          if (d is List) ss = d.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        liveCategories = lc;
        liveStreams = ls;
        vodCategories = vc;
        vodStreams = vs;
        seriesCategories = sc;
        seriesStreams = ss;
        loading = false;
        if (ls.isNotEmpty || vs.isNotEmpty || ss.isNotEmpty) {
          status = 'Lista REAL carregada: ${ls.length} Live + ${vs.length} Filmes + ${ss.length} Series de $baseUrl';
        } else {
          status = 'Servidor respondeu mas lista vazia - Verifica username ${widget.username} / password no $baseUrl - Ou DNS offline';
        }
        if (currentMode == 'LIVE' && lc.isNotEmpty) {
          selectedCategoryId = lc[0]['category_id']?.toString() ?? 'all';
          selectedCategoryName = lc[0]['category_name']?.toString() ?? 'Live';
        } else if (currentMode == 'MOVIES' && vc.isNotEmpty) {
          selectedCategoryId = vc[0]['category_id']?.toString() ?? 'all';
          selectedCategoryName = vc[0]['category_name']?.toString() ?? 'Filmes';
        } else if (currentMode == 'SERIES' && sc.isNotEmpty) {
          selectedCategoryId = sc[0]['category_id']?.toString() ?? 'all';
          selectedCategoryName = sc[0]['category_name']?.toString() ?? 'Series';
        }
      });

      for (int i = 0; i < 30; i++) catNodes.add(FocusNode());
      for (int i = 0; i < 100; i++) channelNodes.add(FocusNode());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (catNodes.isNotEmpty) catNodes[0].requestFocus();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        status = 'Erro ao carregar lista REAL de $baseUrl: $e - Verifica internet e DNS';
      });
    }
  }

  List<Map<String, dynamic>> get currentCategories {
    if (currentMode == 'LIVE') return liveCategories;
    if (currentMode == 'MOVIES') return vodCategories;
    return seriesCategories;
  }

  List<Map<String, dynamic>> get currentItems {
    List<Map<String, dynamic>> all = [];
    if (currentMode == 'LIVE') all = liveStreams;
    else if (currentMode == 'MOVIES') all = vodStreams;
    else all = seriesStreams;

    if (selectedCategoryId == 'all') return all;
    return all.where((item) {
      String catId = item['category_id']?.toString() ?? '';
      return catId == selectedCategoryId;
    }).toList();
  }

  @override
  void dispose() {
    for (var n in catNodes) n.dispose();
    for (var n in channelNodes) n.dispose();
    super.dispose();
  }

  void _switchMode(String mode) {
    setState(() {
      currentMode = mode;
      focusedCategory = 0;
      focusedChannel = 0;
      List<Map<String, dynamic>> cats = currentCategories;
      if (cats.isNotEmpty) {
        selectedCategoryId = cats[0]['category_id']?.toString() ?? 'all';
        selectedCategoryName = cats[0]['category_name']?.toString() ?? mode;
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Image.asset('assets/images/logo.png', width: 30, height: 30, errorBuilder: (c, e, s) => const Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 28)),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('TvAllStream - Lista REAL', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)), Text('${baseUrl} - ${widget.username} - MAC: ${widget.macAddress}', style: const TextStyle(color: Colors.white54, fontSize: 9))]),
                const Spacer(),
                Row(
                  children: [
                    _modeButton('LIVE', 'Live'),
                    const SizedBox(width: 6),
                    _modeButton('MOVIES', 'Movies'),
                    const SizedBox(width: 6),
                    _modeButton('SERIES', 'Series'),
                  ],
                ),
                const SizedBox(width: 10),
                GestureDetector(onTap: () => Navigator.pop(context), child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: const Color(0xFFC5A000), borderRadius: BorderRadius.circular(4)), child: const Text('Voltar', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 10)))),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            color: loading ? Colors.orange.withOpacity(0.2) : Colors.green.withOpacity(0.15),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                if (loading) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFC5A000))),
                if (loading) const SizedBox(width: 8),
                Expanded(child: Text(status, style: const TextStyle(color: Colors.white70, fontSize: 10))),
                GestureDetector(onTap: _loadRealPlaylist, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFC5A000), borderRadius: BorderRadius.circular(4)), child: const Text('Reload Real', style: TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold)))),
              ],
            ),
          ),
          if (loading)
            Expanded(child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const CircularProgressIndicator(color: Color(0xFFC5A000)), const SizedBox(height: 12), Text('A carregar canais REAIS de $baseUrl...', style: const TextStyle(color: Colors.white, fontSize: 13)), const SizedBox(height: 6), Text('MAC ${widget.macAddress} - ${widget.username}/${widget.password}', style: const TextStyle(color: Colors.white54, fontSize: 10))] )))
          else
            Expanded(
              child: Row(
                children: [
                  Container(
                    width: 230,
                    color: const Color(0xFF111111),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(padding: const EdgeInsets.all(10), child: Text('CATEGORIES $currentMode - ${currentCategories.length} categorias REAIS', style: const TextStyle(color: Color(0xFFC5A000), fontSize: 10, fontWeight: FontWeight.bold))),
                        Expanded(
                          child: ListView.builder(
                            itemCount: currentCategories.length,
                            itemBuilder: (context, index) {
                              String catId = currentCategories[index]['category_id']?.toString() ?? 'all';
                              String catName = currentCategories[index]['category_name']?.toString() ?? 'Sem nome';
                              bool isSelected = catId == selectedCategoryId;
                              bool isFocused = focusedCategory == index;
                              return Focus(
                                focusNode: catNodes.length > index ? catNodes[index] : FocusNode(),
                                onFocusChange: (has) { if (has) setState(() => focusedCategory = index); },
                                onKeyEvent: (node, event) { if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA)) { setState(() { selectedCategoryId = catId; selectedCategoryName = catName; }); return KeyEventResult.handled; } return KeyEventResult.ignored; },
                                child: GestureDetector(
                                  onTap: () => setState(() { selectedCategoryId = catId; selectedCategoryName = catName; }),
                                  child: Container(margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), decoration: BoxDecoration(color: isSelected ? const Color(0xFFC5A000) : (isFocused ? Colors.white24 : Colors.transparent), borderRadius: BorderRadius.circular(4), border: Border.all(color: isFocused ? Colors.white : Colors.transparent, width: 1.5)), child: Text(catName, style: TextStyle(color: isSelected ? Colors.black : Colors.white, fontSize: 11, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal))),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$selectedCategoryName - ${currentItems.length} canais REAIS - $currentMode - $baseUrl', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          if (currentItems.isEmpty) Expanded(child: Center(child: Text('Nenhum canal em $selectedCategoryName\nVerifica no servidor $baseUrl\nUsername: ${widget.username} - MAC: ${widget.macAddress}', style: const TextStyle(color: Colors.white54, fontSize: 12), textAlign: TextAlign.center))),
                          if (currentItems.isNotEmpty)
                            Expanded(
                              child: GridView.builder(
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, childAspectRatio: 1.7, crossAxisSpacing: 8, mainAxisSpacing: 8),
                                itemCount: currentItems.length,
                                itemBuilder: (context, index) {
                                  Map<String, dynamic> item = currentItems[index];
                                  String name = item['name']?.toString() ?? item['title']?.toString() ?? 'Sem nome';
                                  String logo = item['stream_icon']?.toString() ?? item['cover']?.toString() ?? '';
                                  bool isFocused = focusedChannel == index;
                                  return Focus(
                                    focusNode: channelNodes.length > index ? channelNodes[index] : FocusNode(),
                                    onFocusChange: (has) { if (has) setState(() => focusedChannel = index); },
                                    onKeyEvent: (node, event) { if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('A reproduzir REAL: $name de $baseUrl'))); return KeyEventResult.handled; } return KeyEventResult.ignored; },
                                    child: GestureDetector(
                                      onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Play REAL: $name'))),
                                      child: Container(
                                        decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(6), border: Border.all(color: isFocused ? const Color(0xFFC5A000) : Colors.white10, width: isFocused ? 1.5 : 1)),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            if (logo.isNotEmpty) Image.network(logo, width: 34, height: 34, errorBuilder: (c, e, s) => Container(width: 30, height: 30, decoration: BoxDecoration(color: const Color(0xFFC5A000), borderRadius: BorderRadius.circular(15)), child: Center(child: Text(name.isNotEmpty ? name[0] : '?', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold))))),
                                            if (logo.isEmpty) Container(width: 30, height: 30, decoration: BoxDecoration(color: const Color(0xFFC5A000), borderRadius: BorderRadius.circular(15)), child: Center(child: Text(name.isNotEmpty ? name[0] : '?', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 11)))),
                                            const SizedBox(height: 4),
                                            Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(name, style: const TextStyle(color: Colors.white, fontSize: 9), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis)),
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
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _modeButton(String mode, String label) {
    bool active = currentMode == mode;
    return GestureDetector(
      onTap: () => _switchMode(mode),
      child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), decoration: BoxDecoration(color: active ? const Color(0xFFC5A000) : Colors.white10, borderRadius: BorderRadius.circular(4)), child: Text(label, style: TextStyle(color: active ? Colors.black : Colors.white, fontSize: 10, fontWeight: FontWeight.bold))),
    );
  }
}
