import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'home_page_tv_final.dart';

class WelcomePageFixed extends StatefulWidget {
  final String macAddress;
  const WelcomePageFixed({super.key, required this.macAddress});

  @override
  State<WelcomePageFixed> createState() => _WelcomePageFixedState();
}

class _WelcomePageFixedState extends State<WelcomePageFixed> {
  final FocusNode rootFocus = FocusNode();
  bool checking = false;
  String errorMsg = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      rootFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    rootFocus.dispose();
    super.dispose();
  }

  Future<bool> _isMacActivated(String mac) async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 8);
      final uri = Uri.parse('https://tvallstream-proxy.abiliorr.workers.dev/?mac=$mac');
      final request = await client.getUrl(uri);
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      client.close();
      if (response.statusCode == 200 && body.isNotEmpty) {
        if (body.toLowerCase().contains('not found')) return false;
        if (body.toLowerCase().contains('not activated')) return false;
        if (body.trim() == '[]') return false;
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _tryEnter() async {
    if (checking) return;
    setState(() {
      checking = true;
      errorMsg = '';
    });
    bool ok = await _isMacActivated(widget.macAddress);
    if (!mounted) return;
    setState(() => checking = false);
    if (ok) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => HomePage(macAddress: widget.macAddress),
        ),
      );
    } else {
      setState(() {
        errorMsg = 'MAC NAO ATIVADO: ${widget.macAddress}';
      });
      rootFocus.requestFocus();
    }
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.gameButtonA) {
      _tryEnter();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Focus(
        focusNode: rootFocus,
        autofocus: true,
        onKeyEvent: _handleKey,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.play_circle_fill,
                color: Color(0xFFC5A000),
                size: 100,
              ),
              const SizedBox(height: 15),
              const Text(
                'TvAllStream',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 30),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 30,
                  vertical: 18,
                ),
                decoration: BoxDecoration(
                  color: Color(0xFF1E1E1E),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Color(0xFFC5A000),
                    width: 1,
                  ),
                ),
                child: Column(
                  children: [
                    const Text(
                      'O TEU MAC',
                      style: TextStyle(
                        color: Colors.white38,
                        fontSize: 11,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.macAddress,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),
              if (errorMsg.isNotEmpty)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 40),
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: Color(0xFF4A0000),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red),
                  ),
                  child: Text(
                    errorMsg,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              if (errorMsg.isNotEmpty) const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 70,
                  vertical: 20,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFC5A000),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Color(0xFFFFD700),
                    width: 4,
                  ),
                ),
                child: checking
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.black,
                              strokeWidth: 2,
                            ),
                          ),
                          SizedBox(width: 12),
                          Text(
                            'A VERIFICAR...',
                            style: TextStyle(
                              color: Colors.black,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      )
                    : const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.login,
                            color: Colors.black,
                            size: 28,
                          ),
                          SizedBox(width: 12),
                          Text(
                            'ENTRAR',
                            style: TextStyle(
                              color: Colors.black,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Carrega OK no centro do comando',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StartupFixed extends StatefulWidget {
  const StartupFixed({super.key});
  @override
  State<StartupFixed> createState() => _StartupFixedState();
}

class _StartupFixedState extends State<StartupFixed> {
  static const platform = MethodChannel('com.tvallstream/device');
  String mac = 'A ler...';
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _getMac();
  }

  Future<void> _getMac() async {
    String m = '54:0A:02:19:8D:5F';
    try {
      final String androidId = await platform.invokeMethod('getAndroidId');
      if (androidId.isNotEmpty && androidId.length >= 12) {
        m = '${androidId.substring(0, 2)}:${androidId.substring(2, 4)}:${androidId.substring(4, 6)}:${androidId.substring(6, 8)}:${androidId.substring(8, 10)}:${androidId.substring(10, 12)}'.toUpperCase();
      } else if (androidId.isNotEmpty) {
        m = androidId;
      }
    } catch (_) {
      m = '54:0A:02:19:8D:5F';
    }
    if (!mounted) return;
    setState(() {
      mac = m;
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
              Icon(
                Icons.play_circle_fill,
                color: Color(0xFFC5A000),
                size: 80,
              ),
              SizedBox(height: 20),
              Text(
                'TvAllStream',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 10),
              CircularProgressIndicator(
                color: Color(0xFFC5A000),
              ),
            ],
          ),
        ),
      );
    }
    return WelcomePageFixed(macAddress: mac);
  }
}
