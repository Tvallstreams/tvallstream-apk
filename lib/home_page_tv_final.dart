import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dashboard_page.dart';

class HomePage extends StatefulWidget {
  final String macAddress;
  const HomePage({super.key, required this.macAddress});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int focusedIndex = 0;
  // 0 = LIVE STREAMS, 1 = VODS, 2 = COLLECTIONS, 3 = Reload, 4 = Playlist Details, 5 = EPG, 6 = Log Out
  final List<FocusNode> focusNodes = List.generate(7, (_) => FocusNode());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      focusNodes[0].requestFocus();
    });
  }

  @override
  void dispose() {
    for (var n in focusNodes) n.dispose();
    super.dispose();
  }

  void _onSelect(int index) {
    if (index == 0) {
      // LIVE STREAMS -> vai para a pagina Live que ja tens (dashboard_page.dart)
      Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress)));
    } else if (index == 1) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress)));
    } else if (index == 6) {
      // Log Out - volta para splash
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFC5A000), width: 1))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(children: [Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 30), SizedBox(width: 10), Text('TvAllStream', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold))]),
                Text('MAC: ${widget.macAddress}', style: const TextStyle(color: Colors.white38, fontSize: 12)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  // LIVE STREAMS GRANDE A ESQUERDA - pagina principal
                  Expanded(
                    flex: 2,
                    child: _buildTvButton(
                      index: 0,
                      title: 'LIVE STREAMS',
                      subtitle: 'Canais em direto',
                      icon: Icons.live_tv,
                      isLarge: true,
                    ),
                  ),
                  const SizedBox(width: 20),
                  // Cards da direita
                  Expanded(
                    flex: 1,
                    child: Column(
                      children: [
                        Expanded(child: Row(children: [Expanded(child: _buildTvButton(index: 1, title: 'VODS', subtitle: 'Filmes e Series', icon: Icons.movie)), const SizedBox(width: 15), Expanded(child: _buildTvButton(index: 2, title: 'COLLECTIONS', subtitle: 'Colecoes', icon: Icons.collections)) ])),
                        const SizedBox(height: 15),
                        Expanded(child: Row(children: [Expanded(child: _buildTvButton(index: 3, title: 'Reload', subtitle: 'Recarregar', icon: Icons.refresh)), const SizedBox(width: 15), Expanded(child: _buildTvButton(index: 4, title: 'Playlist Details', subtitle: 'Detalhes', icon: Icons.info)) ])),
                        const SizedBox(height: 15),
                        Expanded(child: Row(children: [Expanded(child: _buildTvButton(index: 5, title: 'EPG', subtitle: 'Guia TV', icon: Icons.tv)), const SizedBox(width: 15), Expanded(child: _buildTvButton(index: 6, title: 'Log Out', subtitle: 'Sair', icon: Icons.logout)) ])),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text('Usa as setas do comando e prime OK para entrar', style: TextStyle(color: Colors.white38, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildTvButton({required int index, required String title, required String subtitle, required IconData icon, bool isLarge = false}) {
    bool isFocused = focusedIndex == index;
    return Focus(
      focusNode: focusNodes[index],
      onFocusChange: (hasFocus) {
        if (hasFocus) setState(() => focusedIndex = index);
      },
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.space)) {
          _onSelect(index);
          return KeyEventResult.handled;
        }
        // Navegacao com setas - FocusTraversal ja trata, mas garantimos
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        onTap: () => _onSelect(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: isFocused ? const Color(0xFFC5A000) : const Color(0xFF1E1E1E),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isFocused ? const Color(0xFFFFD700) : const Color(0xFF333333), width: isFocused ? 3 : 1),
            boxShadow: isFocused ? [BoxShadow(color: const Color(0xFFC5A000).withOpacity(0.5), blurRadius: 20, spreadRadius: 2)] : [],
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: isLarge ? 90 : 50, color: isFocused ? Colors.black : const Color(0xFFC5A000)),
                SizedBox(height: isLarge ? 20 : 10),
                Text(title, style: TextStyle(color: isFocused ? Colors.black : Colors.white, fontSize: isLarge ? 28 : 16, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                const SizedBox(height: 5),
                Text(subtitle, style: TextStyle(color: isFocused ? Colors.black54 : Colors.white38, fontSize: isLarge ? 14 : 11), textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
