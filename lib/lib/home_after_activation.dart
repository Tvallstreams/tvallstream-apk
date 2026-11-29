import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dashboard_page.dart';

class HomeAfterActivation extends StatefulWidget {
  final String macAddress;
  final String expireDate;
  const HomeAfterActivation({super.key, required this.macAddress, this.expireDate = '30/06/2027'});

  @override
  State<HomeAfterActivation> createState() => _HomeAfterActivationState();
}

class _HomeAfterActivationState extends State<HomeAfterActivation> {
  int focusedIndex = 0;
  // 0 Live, 1 Movies, 2 Series, 3 Account, 4 Change Playlist, 5 Settings, 6 Reload, 7 EXIT
  final List<FocusNode> nodes = List.generate(8, (_) => FocusNode());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      nodes[0].requestFocus();
    });
  }

  @override
  void dispose() {
    for (var n in nodes) n.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (index == 0) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress)));
    } else if (index == 7) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Stack(
        children: [
          CustomPaint(size: Size.infinite, painter: _GoldLinesPainter()),
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 20, right: 25),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text('Current playlist expires: ${widget.expireDate}', style: const TextStyle(color: Colors.white, fontSize: 14)),
                ),
              ),
              const SizedBox(height: 10),
              const Icon(Icons.tv, color: Color(0xFFC5A000), size: 70),
              const SizedBox(height: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: _card(index: 0, title: 'Live', icon: Icons.live_tv, isLarge: true),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        flex: 2,
                        child: Column(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Expanded(child: _card(index: 1, title: 'Movies', icon: Icons.play_circle_outline)),
                                  const SizedBox(width: 15),
                                  Expanded(child: _card(index: 2, title: 'Series', icon: Icons.movie)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 15),
                            Expanded(
                              child: Row(
                                children: [
                                  Expanded(child: _card(index: 3, title: 'Account', icon: Icons.people)),
                                  const SizedBox(width: 15),
                                  Expanded(child: _card(index: 4, title: 'Change Playlist', icon: Icons.swap_horiz)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        flex: 1,
                        child: Column(
                          children: [
                            Expanded(child: _card(index: 5, title: 'Settings', icon: Icons.settings, isSmall: true)),
                            const SizedBox(height: 15),
                            Expanded(child: _card(index: 6, title: 'Reload', icon: Icons.refresh, isSmall: true)),
                            const SizedBox(height: 15),
                            Expanded(child: _card(index: 7, title: 'EXIT', icon: Icons.exit_to_app, isSmall: true)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 12, right: 20),
                child: Align(alignment: Alignment.centerRight, child: Text('v3.9', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold))),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _card({required int index, required String title, required IconData icon, bool isLarge = false, bool isSmall = false}) {
    bool focused = focusedIndex == index;
    return Focus(
      focusNode: nodes[index],
      autofocus: index == 0,
      onFocusChange: (has) {
        if (has) setState(() => focusedIndex = index);
      },
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.space || event.logicalKey == LogicalKeyboardKey.gameButtonA)) {
          _select(index);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        onTap: () => _select(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: focused ? const Color(0xFF8B0000) : const Color(0xFF7A1A1A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: focused ? Colors.white : Colors.transparent, width: focused ? 3 : 1),
            boxShadow: focused ? [BoxShadow(color: Colors.white.withOpacity(0.3), blurRadius: 15)] : [],
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: isLarge ? 90 : isSmall ? 30 : 45, color: Colors.white),
                SizedBox(height: isLarge ? 15 : 8),
                Text(title, style: TextStyle(color: Colors.white, fontSize: isLarge ? 22 : isSmall ? 14 : 16, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GoldLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFC5A000).withOpacity(0.3)..strokeWidth = 2;
    canvas.drawLine(Offset(0, size.height * 0.15), Offset(size.width * 0.35, 0), paint);
    canvas.drawLine(Offset(0, size.height * 0.3), Offset(size.width * 0.5, 0), paint);
    canvas.drawLine(Offset(size.width * 0.55, 0), Offset(size.width, size.height * 0.2), paint);
    canvas.drawLine(Offset(size.width * 0.65, 0), Offset(size.width, size.height * 0.35), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
