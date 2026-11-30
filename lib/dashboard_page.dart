import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

  final List<Map<String, String>> allCategories = [
    {'id': 'FAV', 'name': 'Favorites'},
    {'id': 'MEO', 'name': 'PTI MEO'},
    {'id': 'DESPORTO', 'name': 'PTI MEO DESPORTO'},
    {'id': 'VODAFONE', 'name': 'PTI VODAFONE'},
    {'id': 'VODS', 'name': 'VODS'},
    {'id': 'COLLECTIONS', 'name': 'COLLECTIONS'},
  ];

  final List<Map<String, String>> channels = [
    {'name': 'PT - CANAL 1', 'logo': '1', 'group': 'MEO'},
    {'name': 'PT - CANAL 2', 'logo': '2', 'group': 'MEO'},
    {'name': 'PT - CANAL 3', 'logo': '3', 'group': 'MEO'},
    {'name': 'SPORT TV 1', 'logo': 'S1', 'group': 'DESPORTO'},
    {'name': 'SPORT TV 2', 'logo': 'S2', 'group': 'DESPORTO'},
    {'name': 'VODAFONE SPORT', 'logo': 'VS', 'group': 'VODAFONE'},
    {'name': 'FILME ACAO 1', 'logo': 'F1', 'group': 'VODS'},
    {'name': 'FILME ACAO 2', 'logo': 'F2', 'group': 'VODS'},
    {'name': 'SERIE COLLECTION 1', 'logo': 'C1', 'group': 'COLLECTIONS'},
    {'name': 'SERIE COLLECTION 2', 'logo': 'C2', 'group': 'COLLECTIONS'},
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
  }

  @override
  void dispose() {
    for (var n in catNodes) n.dispose();
    for (var n in channelNodes) n.dispose();
    super.dispose();
  }

  List<Map<String, String>> get filteredChannels {
    if (selectedCategory == 'FAV') return channels.take(3).toList();
    return channels.where((c) => c['group'] == selectedCategory).toList();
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
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('TvAllStream', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)), Text('${widget.dnsUrl} - ${widget.username}', style: const TextStyle(color: Colors.white54, fontSize: 9))]),
                const Spacer(),
                Text('${widget.initialFilter} - ${widget.macAddress}', style: const TextStyle(color: Colors.white54, fontSize: 10)),
                const SizedBox(width: 8),
                GestureDetector(onTap: () => Navigator.pop(context), child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: const Color(0xFFC5A000), borderRadius: BorderRadius.circular(4)), child: const Text('Voltar', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 10)))),
              ],
            ),
          ),
          Container(width: double.infinity, color: const Color(0xFF222222), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5), child: Text('Playlist de ${widget.dnsUrl} com ${widget.username}/${widget.password} - ${filteredChannels.length} canais - MAC: ${widget.macAddress} - Cada MAC diferente enviado pelo cliente', style: const TextStyle(color: Colors.white60, fontSize: 10))),
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 200,
                  color: const Color(0xFF111111),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(padding: const EdgeInsets.all(10), child: Text('CATEGORIES - ${widget.username}', style: const TextStyle(color: Color(0xFFC5A000), fontSize: 10, fontWeight: FontWeight.bold))),
                      Expanded(child: ListView.builder(itemCount: allCategories.length, itemBuilder: (context, index) {
                        bool isSelected = allCategories[index]['id'] == selectedCategory;
                        bool isFocused = focusedCategory == index;
                        return Focus(
                          focusNode: catNodes[index],
                          onFocusChange: (has) { if (has) setState(() => focusedCategory = index); },
                          onKeyEvent: (node, event) { if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA)) { setState(() => selectedCategory = allCategories[index]['id']!); return KeyEventResult.handled; } return KeyEventResult.ignored; },
                          child: GestureDetector(onTap: () => setState(() => selectedCategory = allCategories[index]['id']!), child: Container(margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), decoration: BoxDecoration(color: isSelected ? const Color(0xFFC5A000) : (isFocused ? Colors.white24 : Colors.transparent), borderRadius: BorderRadius.circular(4), border: Border.all(color: isFocused ? Colors.white : Colors.transparent, width: 1.5)), child: Text(allCategories[index]['name']!, style: TextStyle(color: isSelected ? Colors.black : Colors.white, fontSize: 11, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)))),
                        );
                      })),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${selectedCategory} - ${filteredChannels.length} canais', style: const TextStyle(color: Colors.white, fontSize: 11)),
                        const SizedBox(height: 8),
                        Expanded(child: GridView.builder(gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, childAspectRatio: 1.6, crossAxisSpacing: 8, mainAxisSpacing: 8), itemCount: filteredChannels.length, itemBuilder: (context, index) {
                          bool isFocused = focusedChannel == index;
                          return Focus(
                            focusNode: channelNodes[index],
                            onFocusChange: (has) { if (has) setState(() => focusedChannel = index); },
                            onKeyEvent: (node, event) { if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Play ${filteredChannels[index]['name']} de ${widget.dnsUrl}'))); return KeyEventResult.handled; } return KeyEventResult.ignored; },
                            child: GestureDetector(onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Play ${filteredChannels[index]['name']}'))), child: Container(decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(6), border: Border.all(color: isFocused ? const Color(0xFFC5A000) : Colors.white10, width: isFocused ? 1.5 : 1)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Container(width: 30, height: 30, decoration: BoxDecoration(color: const Color(0xFFC5A000), borderRadius: BorderRadius.circular(15)), child: Center(child: Text(filteredChannels[index]['logo']!, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 10)))), const SizedBox(height: 4), Text(filteredChannels[index]['name']!, style: const TextStyle(color: Colors.white, fontSize: 9), textAlign: TextAlign.center, maxLines: 2)])))),
                          );
                        })),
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
