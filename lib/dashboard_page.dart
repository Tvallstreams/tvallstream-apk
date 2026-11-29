import 'package:flutter/material.dart';
import 'player_page.dart';

class DashboardPage extends StatelessWidget {
  final Map<String, dynamic>? account;
  final String macAddress;
  final String? initialAction;

  const DashboardPage({
    super.key,
    this.account,
    required this.macAddress,
    this.initialAction,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveAccount = account ?? {
      'mac': macAddress,
      'dns_url': 'https://cf.tvallstream.net',
      'username': '',
      'password': '',
    };

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Stack(
        children: [
          // Fundo com linhas diagonais douradas
          Positioned.fill(
            child: CustomPaint(
              painter: _DiagonalLinesPainter(),
            ),
          ),
          // Conteúdo
          SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1A1A1A),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFC5A000).withOpacity(0.3)),
                            ),
                            child: const Icon(Icons.play_arrow_rounded, color: Color(0xFFC5A000), size: 20),
                          ),
                          const SizedBox(width: 12),
                          const Text('Tvallstream', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 1)),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A1A1A),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Text(
                          '${TimeOfDay.now().format(context)} | Sat, Nov 28',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                // Grid principal
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // LIVE STREAMS grande à esquerda
                        Expanded(
                          flex: 3,
                          child: _HomeCard(
                            isLarge: true,
                            icon: Icons.live_tv_rounded,
                            title: 'LIVE\nSTREAMS',
                            onTap: () {
                              Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPage(account: effectiveAccount, initialAction: 'get_live_streams')));
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        // Coluna direita com 2 linhas
                        Expanded(
                          flex: 7,
                          child: Column(
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Expanded(child: _HomeCard(icon: Icons.movie_filter_rounded, title: 'VODS', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPage(account: effectiveAccount, initialAction: 'get_vod_streams'))))),
                                    const SizedBox(width: 16),
                                    Expanded(child: _HomeCard(icon: Icons.collections_rounded, title: 'COLLECTIONS', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPage(account: effectiveAccount, initialAction: 'get_series'))))),
                                    const SizedBox(width: 16),
                                    Expanded(child: _HomeCard(icon: Icons.refresh_rounded, title: 'Reload', onTap: () {
                                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('A recarregar lista...')));
                                    })),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Expanded(
                                child: Row(
                                  children: [
                                    Expanded(child: _HomeCard(icon: Icons.person_rounded, title: 'Playlist Details', onTap: () {
                                      showDialog(context: context, builder: (_) => AlertDialog(
                                        backgroundColor: const Color(0xFF1E1E1E),
                                        title: const Text('Playlist Details', style: TextStyle(color: Colors.white)),
                                        content: Text('MAC: $macAddress\nDNS: ${effectiveAccount['dns_url']}', style: const TextStyle(color: Colors.white70)),
                                        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar', style: TextStyle(color: Color(0xFFC5A000))))],
                                      ));
                                    })),
                                    const SizedBox(width: 16),
                                    Expanded(child: _HomeCard(icon: Icons.assignment_rounded, title: 'EPG', onTap: () {
                                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('EPG em breve')));
                                    })),
                                    const SizedBox(width: 16),
                                    Expanded(child: _HomeCard(icon: Icons.logout_rounded, title: 'Log Out', onTap: () {
                                      Navigator.pop(context);
                                    })),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeCard extends StatefulWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool isLarge;
  const _HomeCard({required this.icon, required this.title, required this.onTap, this.isLarge = false});

  @override
  State<_HomeCard> createState() => _HomeCardState();
}

class _HomeCardState extends State<_HomeCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _focused = true),
      onExit: (_) => setState(() => _focused = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: _focused ? const Color(0xFFC5A000).withOpacity(0.15) : const Color(0xFF1A1A1A),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _focused ? const Color(0xFFC5A000) : Colors.white.withOpacity(0.08),
              width: _focused ? 1.5 : 1,
            ),
            boxShadow: _focused ? [BoxShadow(color: const Color(0xFFC5A000).withOpacity(0.3), blurRadius: 20, spreadRadius: 1)] : [],
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: widget.isLarge ? MainAxisAlignment.center : MainAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(widget.icon, color: _focused ? const Color(0xFFC5A000) : Colors.white70, size: widget.isLarge ? 32 : 24),
                ),
                const Spacer(),
                Text(
                  widget.title,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: widget.isLarge ? 26 : 15,
                    fontWeight: FontWeight.bold,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DiagonalLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFC5A000).withOpacity(0.04)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    for (double i = -size.height; i < size.width; i += 80) {
      canvas.drawLine(Offset(i, 0), Offset(i + size.height, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
