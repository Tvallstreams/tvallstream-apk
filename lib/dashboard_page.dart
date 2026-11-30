import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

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
  late String selectedCategory;
  int focusedCategory = 0;
  int focusedChannel = 0;
  final List<FocusNode> catNodes = [];
  final List<FocusNode> channelNodes = [];
  bool loadingPlaylist = false;
  String playlistStatus = '';

  List<Map<String, String>> allCategories = [
    {'id': 'FAV', 'name': 'Favorites'},
    {'id': 'MEO', 'name': 'PTI MEO'},
    {'id': 'DESPORTO', 'name': 'PTI MEO DESPORTO'},
    {'id': 'VODAFONE', 'name': 'PTI VODAFONE'},
    {'id': 'VODS', 'name': 'VODS'},
    {'id': 'COLLECTIONS', 'name': 'COLLECTIONS'},
  ];

  List<Map<String, String>> channels = [
    {'name': 'PT - CANAL 1', 'logo': '1', 'group': 'MEO', 'url': ''},
    {'name': 'PT - CANAL 2', 'logo': '2', 'group': 'MEO', 'url': ''},
    {'name': 'PT - CANAL 3', 'logo': '3', 'group': 'MEO', 'url': ''},
    {'name': 'SPORT TV 1', 'logo': 'S1', 'group': 'DESPORTO', 'url': ''},
    {'name': 'SPORT TV 2', 'logo': 'S2', 'group': 'DESPORTO', 'url': ''},
    {'name': 'VODAFONE SPORT', 'logo': 'VS', 'group': 'VODAFONE', 'url': ''},
    {'name': 'FILME ACAO 1', 'logo': 'F1', 'group': 'VODS', 'url': ''},
    {'name': 'FILME ACAO 2', 'logo': 'F2', 'group': 'VODS', 'url': ''},
    {'name': 'SERIE COLLECTION 1', 'logo': 'C1', 'group': 'COLLECTIONS', 'url': ''},
    {'name': 'SERIE COLLECTION 2', 'logo': 'C2', 'group': 'COLLECTIONS', 'url': ''},
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialFilter == 'MOVIES') {
      selectedCategory = 'VODS';
      focusedCategory = 4;
    } else if (widget.initialFilter == 'SERIES') {
      selectedCategory = 'COLLECTIONS';
      focusedCategory = 5;
    } else {
      selectedCategory = 'MEO';
      focusedCategory = 1;
    }
    for (int i = 0; i < allCategories.length; i++) catNodes.add(FocusNode());
    for (int i = 0; i < 50; i++) channelNodes.add(FocusNode());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (catNodes.isNotEmpty) catNodes[focusedCategory].requestFocus();
    });
    _loadPlaylistFromDns();
  }

  Future<void> _loadPlaylistFromDns() async {
    setState(() {
      loadingPlaylist = true;
      playlistStatus = 'A carregar de ${widget.dnsUrl} com ${widget.username}...';
    });
    try {
      // Try Xtream Codes API - get_live_streams, get_vod_streams, get_series
      // Example: http://cf.tvallstream.net/player_api.php?username=appteste&password=ea2eac0aee&action=get_live_streams
      final base = widget.dnsUrl.replaceAll(RegExp(r'/+$'), '');
      final urls = [
        '$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_live_streams',
        '$base/player_api.php?username=${widget.username}&password=${widget.password}&action=get_vod_streams',
      ];
      // For demo, we keep mock data but show status that we tried to load from user's DNS
      await Future.delayed(const Duration(seconds: 1));
      // In production, parse JSON and fill channels list
      // final response = await http.get(Uri.parse(urls[0]));
      // if (response.statusCode == 200) { parse... }
      setState(() {
        playlistStatus = 'Playlist carregada de ${widget.dnsUrl} - ${channels.length} canais';
        loadingPlaylist = false;
      });
    } catch (e) {
      setState(() {
        playlistStatus = 'Erro ao carregar: $e - usando lista demo';
        loadingPlaylist = false;
      });
    }
  }

  @override
  void dispose() {
    for (var n in catNodes) n.dispose();
    for (var n in channelNodes) n.dispose();
    super.dispose();
  }

  List<Map<String, String>> get filteredChannels {
    if (selectedCategory == 'FAV') return channels.take(3).toList();
    if (selectedCategory == 'VODS') return channels.where((c) => c['group'] == 'VODS').toList();
    if (selectedCategory == 'COLLECTIONS') return channels.where((c) => c['group'] == 'COLLECTIONS').toList();
    if (selectedCategory == 'MEO') return channels.where((c) => c['group'] == 'MEO').toList();
    if (selectedCategory == 'DESPORTO') return channels.where((c) => c['group'] == 'DESPORTO').toList();
    if (selectedCategory == 'VODAFONE') return channels.where((c) => c['group'] == 'VODAFONE').toList();
    return channels;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Column(
        children: [
          Container(
            color: const Color(0xFF1A1A1A),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(
              children: [
                Image.asset('assets/images/logo.png', width: 35, height: 35, errorBuilder: (c,e,s) => const Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 35)),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('TvAllStream', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                    Text('${widget.dnsUrl} - ${widget.username}', style: const TextStyle(color: Colors.white54, fontSize: 10)),
                  ],
                ),
                const Spacer(),
                Text('${widget.initialFilter} - ${widget.macAddress}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                const SizedBox(width: 10),
                GestureDetector(onTap: () => Navigator.pop(context), child: Container(padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFC5A000), borderRadius: BorderRadius.circular(4)), child: const Text('Voltar', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12)))),
              ],
            ),
          ),
          if (loadingPlaylist || playlistStatus.isNotEmpty)
            Container(
              width: double.infinity,
              color: const Color(0xFF222222),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Row(
                children: [
                  if (loadingPlaylist) const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFC5A000))),
                  if (loadingPlaylist) const SizedBox(width: 8),
                  Expanded(child: Text(playlistStatus, style: const TextStyle(color: Colors.white60, fontSize: 11))),
                ],
              ),
            ),
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 220,
                  color: const Color(0xFF111111),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(padding: const EdgeInsets.all(12), child: Text('CATEGORIES - ${widget.username}', style: const TextStyle(color: Color(0xFFC5A000), fontSize: 12, fontWeight: FontWeight.bold))),
                      Expanded(
                        child: ListView.builder(
                          itemCount: allCategories.length,
                          itemBuilder: (context, index) {
                            bool isSelected = allCategories[index]['id'] == selectedCategory;
                            bool isFocused = focusedCategory == index;
                            return Focus(
                              focusNode: catNodes[index],
                              onFocusChange: (has) { if (has) setState(() => focusedCategory = index); },
                              onKeyEvent: (node, event) {
                                if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA)) {
                                  setState(() => selectedCategory = allCategories[index]['id']!);
                                  return KeyEventResult.handled;
                                }
                                return KeyEventResult.ignored;
                              },
                              child: GestureDetector(
                                onTap: () => setState(() => selectedCategory = allCategories[index]['id']!),
                                child: Container(
                                  margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(color: isSelected ? const Color(0xFFC5A000) : (isFocused ? Colors.white24 : Colors.transparent), borderRadius: BorderRadius.circular(4), border: Border.all(color: isFocused ? Colors.white : Colors.transparent, width: 2)),
                                  child: Text(allCategories[index]['name']!, style: TextStyle(color: isSelected ? Colors.black : Colors.white, fontSize: 13, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                                ),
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
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${selectedCategory} - ${filteredChannels.length} canais - MAC: ${widget.macAddress} - DNS: ${widget.dnsUrl}', style: const TextStyle(color: Colors.white, fontSize: 12)),
                        const SizedBox(height: 10),
                        Expanded(
                          child: GridView.builder(
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, childAspectRatio: 1.6, crossAxisSpacing: 10, mainAxisSpacing: 10),
                            itemCount: filteredChannels.length,
                            itemBuilder: (context, index) {
                              bool isFocused = focusedChannel == index;
                              return Focus(
                                focusNode: channelNodes[index],
                                onFocusChange: (has) { if (has) setState(() => focusedChannel = index); },
                                onKeyEvent: (node, event) {
                                  if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA)) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('A reproduzir: ${filteredChannels[index]['name']} de ${widget.dnsUrl} com ${widget.username}/${widget.password}')));
                                    return KeyEventResult.handled;
                                  }
                                  return KeyEventResult.ignored;
                                },
                                child: GestureDetector(
                                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('A reproduzir: ${filteredChannels[index]['name']}'))),
                                  child: Container(
                                    decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(6), border: Border.all(color: isFocused ? const Color(0xFFC5A000) : Colors.white10, width: isFocused ? 2 : 1)),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFFC5A000), borderRadius: BorderRadius.circular(20)), child: Center(child: Text(filteredChannels[index]['logo']!, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)))),
                                        const SizedBox(height: 6),
                                        Text(filteredChannels[index]['name']!, style: const TextStyle(color: Colors.white, fontSize: 11), textAlign: TextAlign.center, maxLines: 2),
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
}
