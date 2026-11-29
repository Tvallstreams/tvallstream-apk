import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'home_after_activation.dart';

// FLUXO IGUAL AO TEU OUTRO APP TVALLSTREAM PLUS da Play Store
// Fotos: playlist com Add Playlist + Your MAC is Activated + Mac Address + Device Key + CONTINUE/CANCEL

class WelcomeFlowPlayStore extends StatefulWidget {
  const WelcomeFlowPlayStore({super.key});
  @override
  State<WelcomeFlowPlayStore> createState() => _WelcomeFlowPlayStoreState();
}

class _WelcomeFlowPlayStoreState extends State<WelcomeFlowPlayStore> {
  static const platform = MethodChannel('com.tvallstream/device');
  String mac = 'A ler...';
  String deviceKey = '...';
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _getMacAndKey();
  }

  Future<void> _getMacAndKey() async {
    String m = '3e:22:aa:2a:92:f6:d7:ff';
    String key = '136115';
    try {
      final String androidId = await platform.invokeMethod('getAndroidId');
      if (androidId.isNotEmpty && androidId.length >= 12) {
        m = '${androidId.substring(0, 2)}:${androidId.substring(2, 4)}:${androidId.substring(4, 6)}:${androidId.substring(6, 8)}:${androidId.substring(8, 10)}:${androidId.substring(10, 12)}:${androidId.substring(12, androidId.length > 14 ? 14 : androidId.length)}'.toLowerCase();
        // Device Key = ultimos 6 digitos do androidId ou random
        key = androidId.substring(androidId.length - 6);
        if (int.tryParse(key) == null) {
          key = (androidId.hashCode.abs() % 900000 + 100000).toString();
        }
      } else if (androidId.isNotEmpty) {
        m = androidId;
        key = (androidId.hashCode.abs() % 900000 + 100000).toString();
      }
    } catch (_) {
      m = '3e:22:aa:2a:92:f6:d7:ff';
      key = '136115';
    }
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
      return const Scaffold(
        backgroundColor: Color(0xFF0A0A0A),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 80),
              SizedBox(height: 20),
              Text('TvAllStream', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
              SizedBox(height: 10),
              CircularProgressIndicator(color: Color(0xFFC5A000)),
            ],
          ),
        ),
      );
    }
    // Pagina 1 igual a foto 1 - Playlist
    return PlaylistActivatedPage(macAddress: mac, deviceKey: deviceKey);
  }
}

class PlaylistActivatedPage extends StatefulWidget {
  final String macAddress;
  final String deviceKey;
  const PlaylistActivatedPage({super.key, required this.macAddress, required this.deviceKey});

  @override
  State<PlaylistActivatedPage> createState() => _PlaylistActivatedPageState();
}

class _PlaylistActivatedPageState extends State<PlaylistActivatedPage> {
  final FocusNode focus1 = FocusNode();
  final FocusNode focus2 = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      focus1.requestFocus();
    });
  }

  @override
  void dispose() {
    focus1.dispose();
    focus2.dispose();
    super.dispose();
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
              const Padding(
                padding: EdgeInsets.only(top: 15, left: 20),
                child: Align(alignment: Alignment.centerLeft, child: Icon(Icons.play_circle_filled, color: Colors.white38, size: 30)),
              ),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Focus(
                            focusNode: focus1,
                            autofocus: true,
                            onKeyEvent: (node, event) {
                              if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter)) {
                                Navigator.push(context, MaterialPageRoute(builder: (_) => DemoContentPage(macAddress: widget.macAddress, deviceKey: widget.deviceKey)));
                                return KeyEventResult.handled;
                              }
                              return KeyEventResult.ignored;
                            },
                            child: GestureDetector(
                              onTap: () {
                                Navigator.push(context, MaterialPageRoute(builder: (_) => DemoContentPage(macAddress: widget.macAddress, deviceKey: widget.deviceKey)));
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                                decoration: BoxDecoration(color: const Color(0xFF5A3D8A), borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.white, width: 2)),
                                child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.add, color: Colors.white, size: 20), SizedBox(width: 8), Text('Add Playlist', style: TextStyle(color: Colors.white, fontSize: 14))]),
                              ),
                            ),
                          ),
                          const SizedBox(height: 40),
                          const Text('The best player', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          const Text('Welcome to the best player. Have fun watching.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Open Website', style: TextStyle(color: Color(0xFF8A6BCF), backgroundColor: Color(0xFF3A2A5A), fontSize: 12)),
                          const SizedBox(height: 15),
                          const Text('Your MAC is Activated.', style: TextStyle(color: Colors.white, fontSize: 14)),
                          const SizedBox(height: 10),
                          const Text('https://tvallstream.com/app/', style: TextStyle(color: Color(0xFFFFD700), fontSize: 14, decoration: TextDecoration.underline)),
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
              const Padding(padding: EdgeInsets.only(bottom: 10, right: 20), child: Align(alignment: Alignment.centerRight, child: Text('v3.5', style: TextStyle(color: Colors.white, fontSize: 12)))),
            ],
          ),
        ],
      ),
    );
  }
}

class DemoContentPage extends StatefulWidget {
  final String macAddress;
  final String deviceKey;
  const DemoContentPage({super.key, required this.macAddress, required this.deviceKey});

  @override
  State<DemoContentPage> createState() => _DemoContentPageState();
}

class _DemoContentPageState extends State<DemoContentPage> {
  final FocusNode focusContinue = FocusNode();
  final FocusNode focusCancel = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      focusContinue.requestFocus();
    });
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
          CustomPaint(size: Size.infinite, painter: _GoldLinesPainter()),
          Column(
            children: [
              Align(alignment: Alignment.centerRight, child: Padding(padding: const EdgeInsets.only(top: 15, right: 20), child: Icon(Icons.play_circle_filled, color: Colors.white38, size: 40))),
              Expanded(
                child: Center(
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
                              if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter)) {
                                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeAfterActivation(macAddress: widget.macAddress, expireDate: '30/06/2027')));
                                return KeyEventResult.handled;
                              }
                              if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.arrowRight) {
                                focusCancel.requestFocus();
                                return KeyEventResult.handled;
                              }
                              return KeyEventResult.ignored;
                            },
                            child: GestureDetector(
                              onTap: () {
                                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeAfterActivation(macAddress: widget.macAddress, expireDate: '30/06/2027')));
                              },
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
                              if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter)) {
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
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GoldLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFC5A000).withOpacity(0.4)..strokeWidth = 2;
    canvas.drawLine(Offset(0, size.height * 0.2), Offset(size.width * 0.4, 0), paint);
    canvas.drawLine(Offset(0, size.height * 0.35), Offset(size.width * 0.5, 0), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
