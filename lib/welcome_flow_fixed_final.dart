import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dashboard_page.dart';

class WelcomeFlowPlayStoreFixed extends StatefulWidget {
  const WelcomeFlowPlayStoreFixed({super.key});
  @override
  State<WelcomeFlowPlayStoreFixed> createState() => _WelcomeFlowPlayStoreFixedState();
}

class _WelcomeFlowPlayStoreFixedState extends State<WelcomeFlowPlayStoreFixed> {
  static const platform = MethodChannel('com.tvallstream/device');
  String mac = 'A ler...';
  String deviceKey = '...';
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _getMac();
  }

  Future<void> _getMac() async {
    String m = '55:69:00:97:20:73:12:34';
    String key = '122998';
    try {
      final String androidId = await platform.invokeMethod('getAndroidId');
      if (androidId.isNotEmpty && androidId.length >= 12) {
        String clean = androidId.replaceAll(':', '').toLowerCase();
        if (clean.length >= 12) {
          m = '${clean.substring(0, 2)}:${clean.substring(2, 4)}:${clean.substring(4, 6)}:${clean.substring(6, 8)}:${clean.substring(8, 10)}:${clean.substring(10, 12)}';
          if (clean.length >= 14) m += ':${clean.substring(12, 14)}';
          if (clean.length >= 16) m += ':${clean.substring(14, 16)}';
        }
        key = (androidId.hashCode.abs() % 900000 + 100000).toString();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      mac = m;
      deviceKey = key;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset('assets/images/logo.png', width: 120, height: 120, errorBuilder: (c, e, s) => const Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 80)),
              const SizedBox(height: 20),
              const Text('TvAllStream', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              const CircularProgressIndicator(color: Color(0xFFC5A000)),
            ],
          ),
        ),
      );
    }
    return PlaylistPage(macAddress: mac, deviceKey: deviceKey);
  }
}

class PlaylistPage extends StatefulWidget {
  final String macAddress;
  final String deviceKey;
  const PlaylistPage({super.key, required this.macAddress, required this.deviceKey});
  @override
  State<PlaylistPage> createState() => _PlaylistPageState();
}

class _PlaylistPageState extends State<PlaylistPage> {
  final FocusNode focusAdd = FocusNode();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => focusAdd.requestFocus());
  }

  @override
  void dispose() {
    focusAdd.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Stack(
        children: [
          CustomPaint(size: Size.infinite, painter: GoldLines()),
          Column(
            children: [
              const SizedBox(height: 15),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Focus(
                            focusNode: focusAdd,
                            autofocus: true,
                            onKeyEvent: (node, event) {
                              if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA)) {
                                Navigator.push(context, MaterialPageRoute(builder: (_) => DemoPage(macAddress: widget.macAddress, deviceKey: widget.deviceKey)));
                                return KeyEventResult.handled;
                              }
                              return KeyEventResult.ignored;
                            },
                            child: GestureDetector(
                              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DemoPage(macAddress: widget.macAddress, deviceKey: widget.deviceKey))),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                                decoration: BoxDecoration(color: const Color(0xFF5A3D8A), borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.white, width: 2)),
                                child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.add, color: Colors.white, size: 20), SizedBox(width: 8), Text('Add Playlist', style: TextStyle(color: Colors.white, fontSize: 14))]),
                              ),
                            ),
                          ),
                          const SizedBox(height: 40),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Image.asset('assets/images/logo.png', width: 60, height: 60, errorBuilder: (c, e, s) => const Icon(Icons.tv, color: Color(0xFFC5A000), size: 50)),
                              const SizedBox(width: 10),
                              const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('The best player', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                                  Text('Welcome to the best player.\nHave fun watching.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Open Website', style: TextStyle(color: Color(0xFF8A6BCF), fontSize: 12)),
                          const SizedBox(height: 15),
                          const Text('Your MAC is Activated.', style: TextStyle(color: Colors.white, fontSize: 14)),
                          const SizedBox(height: 10),
                          const Text('https://tvallstream.com/app/', style: TextStyle(color: Color(0xFFFFD700), fontSize: 14)),
                          const SizedBox(height: 10),
                          const Text('To add/manage the playlists,\nuse following values on website:', style: TextStyle(color: Colors.white54, fontSize: 11)),
                          const SizedBox(height: 12),
                          const Text('Mac Address', style: TextStyle(color: Colors.white, fontSize: 12)),
                          Text(widget.macAddress, style: const TextStyle(color: Color(0xFFFFD700), fontSize: 14, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          const Text('Device Key', style: TextStyle(color: Colors.white, fontSize: 12)),
                          Text(widget.deviceKey, style: const TextStyle(color: Color(0xFFFFD700), fontSize: 16, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Padding(padding: EdgeInsets.only(bottom: 10, right: 20), child: Align(alignment: Alignment.centerRight, child: Text('v3.9', style: TextStyle(color: Colors.white, fontSize: 12)))),
            ],
          ),
        ],
      ),
    );
  }
}

class DemoPage extends StatefulWidget {
  final String macAddress;
  final String deviceKey;
  const DemoPage({super.key, required this.macAddress, required this.deviceKey});
  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  final FocusNode focusContinue = FocusNode();
  final FocusNode focusCancel = FocusNode();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => focusContinue.requestFocus());
  }

  @override
  void dispose() {
    focusContinue.dispose();
    focusCancel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Stack(
        children: [
          CustomPaint(size: Size.infinite, painter: GoldLines()),
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('You have not uploaded your playlist yet, you can continue with\nour demo content or upload your playlist in following website.', style: TextStyle(color: Colors.white, fontSize: 13), textAlign: TextAlign.center),
                const SizedBox(height: 15),
                const Text('https://tvallstream.com/app/', style: TextStyle(color: Color(0xFFFFD700), fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                const Text('Mac Address', style: TextStyle(color: Colors.white, fontSize: 14)),
                Text(widget.macAddress, style: const TextStyle(color: Color(0xFFFFD700), fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                const Text('Device Key', style: TextStyle(color: Colors.white, fontSize: 14)),
                Text(widget.deviceKey, style: const TextStyle(color: Color(0xFFFFD700), fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 30),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Focus(
                      focusNode: focusContinue,
                      autofocus: true,
                      onKeyEvent: (node, event) {
                        if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA)) {
                          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeAfterActivationPage(macAddress: widget.macAddress)));
                          return KeyEventResult.handled;
                        }
                        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.arrowRight) {
                          focusCancel.requestFocus();
                          return KeyEventResult.handled;
                        }
                        return KeyEventResult.ignored;
                      },
                      child: GestureDetector(
                        onTap: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeAfterActivationPage(macAddress: widget.macAddress))),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
                          decoration: BoxDecoration(color: const Color(0xFF5A3D8A), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white, width: 2)),
                          child: const Text('CONTINUE', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Focus(
                      focusNode: focusCancel,
                      onKeyEvent: (node, event) {
                        if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA)) {
                          Navigator.pop(context);
                          return KeyEventResult.handled;
                        }
                        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.arrowLeft) {
                          focusContinue.requestFocus();
                          return KeyEventResult.handled;
                        }
                        return KeyEventResult.ignored;
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
                        decoration: BoxDecoration(color: const Color(0xFF5A3D8A), borderRadius: BorderRadius.circular(20)),
                        child: const Text('CANCEL', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class HomeAfterActivationPage extends StatefulWidget {
  final String macAddress;
  const HomeAfterActivationPage({super.key, required this.macAddress});
  @override
  State<HomeAfterActivationPage> createState() => _HomeAfterActivationPageState();
}

class _HomeAfterActivationPageState extends State<HomeAfterActivationPage> {
  int focusedIndex = 0;
  final List<FocusNode> nodes = List.generate(8, (_) => FocusNode());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => nodes[0].requestFocus());
  }

  @override
  void dispose() {
    for (var n in nodes) n.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (index == 0) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress)));
    } else if (index == 1) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress)));
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Movies - a carregar lista VOD')));
    } else if (index == 2) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardPage(macAddress: widget.macAddress)));
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Series - a carregar lista Series')));
    } else if (index == 3) {
      showDialog(context: context, builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Account', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('MAC: ${widget.macAddress}', style: const TextStyle(color: Color(0xFFFFD700))),
            const SizedBox(height: 8),
            const Text('Expires: 30/06/2027', style: TextStyle(color: Colors.white)),
            const SizedBox(height: 8),
            const Text('Version: v3.9', style: TextStyle(color: Colors.white)),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK', style: TextStyle(color: Color(0xFFC5A000))))],
      ));
    } else if (index == 4) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PlaylistPage(macAddress: widget.macAddress, deviceKey: '...')));
    } else if (index == 5) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings - em breve')));
    } else if (index == 6) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Reloading playlist...')));
      setState(() {});
    } else if (index == 7) {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Stack(
        children: [
          CustomPaint(size: Size.infinite, painter: GoldLines()),
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 20, right: 25),
                child: Align(alignment: Alignment.centerRight, child: Text('Current playlist expires: 30/06/2027 - MAC: ${widget.macAddress}', style: const TextStyle(color: Colors.white, fontSize: 12))),
              ),
              const SizedBox(height: 10),
              Image.asset('assets/images/logo.png', width: 80, height: 80, errorBuilder: (c, e, s) => const Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 60)),
              const SizedBox(height: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(flex: 2, child: _card(index: 0, title: 'Live', icon: Icons.live_tv, isLarge: true)),
                      const SizedBox(width: 20),
                      Expanded(
                        flex: 2,
                        child: Column(
                          children: [
                            Expanded(child: Row(children: [Expanded(child: _card(index: 1, title: 'Movies', icon: Icons.play_circle_outline)), const SizedBox(width: 15), Expanded(child: _card(index: 2, title: 'Series', icon: Icons.movie))])),
                            const SizedBox(height: 15),
                            Expanded(child: Row(children: [Expanded(child: _card(index: 3, title: 'Account', icon: Icons.people)), const SizedBox(width: 15), Expanded(child: _card(index: 4, title: 'Change Playlist', icon: Icons.swap_horiz))])),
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
              Padding(
                padding: const EdgeInsets.only(bottom: 10, left: 20, right: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Image.asset('assets/images/logo.png', width: 40, height: 40, errorBuilder: (c, e, s) => const Icon(Icons.tv, color: Color(0xFFC5A000), size: 30)),
                    const Text('v3.9', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                  ],
                ),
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
        if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA || event.logicalKey == LogicalKeyboardKey.space)) {
          _select(index);
          return KeyEventResult.handled;
        }
        if (event is KeyDownEvent) {
          int next = focusedIndex;
          if (event.logicalKey == LogicalKeyboardKey.arrowRight && focusedIndex % 4 != 3) next = focusedIndex + 1;
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft && focusedIndex % 4 != 0) next = focusedIndex - 1;
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) next = (focusedIndex + 2) % 8;
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) next = (focusedIndex - 2 + 8) % 8;
          if (next != focusedIndex) {
            nodes[next].requestFocus();
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        onTap: () => _select(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(color: focused ? const Color(0xFF8B0000) : const Color(0xFF7A1A1A), borderRadius: BorderRadius.circular(8), border: Border.all(color: focused ? Colors.white : Colors.transparent, width: focused ? 3 : 1)),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: isLarge ? 70 : isSmall ? 28 : 40, color: Colors.white),
                SizedBox(height: isLarge ? 10 : 6),
                Text(title, style: TextStyle(color: Colors.white, fontSize: isLarge ? 18 : isSmall ? 12 : 14, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GoldLines extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFC5A000).withOpacity(0.3)..strokeWidth = 2;
    canvas.drawLine(Offset(0, size.height * 0.2), Offset(size.width * 0.4, 0), paint);
    canvas.drawLine(Offset(0, size.height * 0.35), Offset(size.width * 0.5, 0), paint);
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
