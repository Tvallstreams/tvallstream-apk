
// welcome_page.dart - BUILD 226

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard_page.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WState();
}

class _WState extends State<WelcomePage> {
  final supabase = Supabase.instance.client;
  final FocusNode focusNode = FocusNode();

  String deviceId = '';
  String msg = '';
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Eliminar credenciais antigas.
      for (final key in [
        'mac',
        'dns',
        'username',
        'password',
        'expire',
      ]) {
        await prefs.remove(key);
      }

      if (supabase.auth.currentSession == null) {
        await supabase.auth.signInAnonymously();
      }

      final user = supabase.auth.currentUser;

      if (user == null) {
        throw StateError('Sessao indisponivel');
      }

      if (!mounted) return;

      setState(() {
        deviceId = user.id;
        loading = false;
        msg = 'A carregar a autorizacao...';
      });

      await _go();
    } catch (_) {
      if (!mounted) return;

      setState(() {
        loading = false;
        msg = 'Erro de ligacao. Tenta novamente.';
      });
    }
  }

  Future<void> _go() async {
    if (loading) return;

    if (deviceId.isEmpty) {
      setState(() => loading = true);
      await _prepare();
      return;
    }

    setState(() {
      loading = true;
      msg = '';
    });

    try {
      final data = await supabase
          .from('mac_users')
          .select(
            'mac_address,dns_url,username,password,expire_date',
          )
          .eq('auth_user_id', deviceId)
          .maybeSingle()
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;

      if (data == null) {
        setState(() {
          loading = false;
          msg = 'Aparelho aguarda ativacao ou renovacao.';
        });
        return;
      }

      final mac = (data['mac_address'] ?? '').toString();
      final dns = (data['dns_url'] ?? '').toString();
      final user = (data['username'] ?? '').toString();
      final pass = (data['password'] ?? '').toString();
      final exp = (data['expire_date'] ?? '').toString();

      if (mac.isEmpty ||
          dns.isEmpty ||
          user.isEmpty ||
          pass.isEmpty ||
          exp.isEmpty) {
        setState(() {
          loading = false;
          msg = 'Licenca incompleta. Contacta o suporte.';
        });
        return;
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => DashboardPage(
            mac: mac,
            dnsUrl: dns,
            username: user,
            password: pass,
            expireDate: exp,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      setState(() {
        loading = false;
        msg = 'Nao foi possivel verificar a licenca.';
      });
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA) {
      if (!loading) _go();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Focus(
        focusNode: focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'TvAllStream',
                  style: TextStyle(
                    color: Color(0xFFFFD700),
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'BUILD 226',
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  width: 500,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1A1A),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'IDENTIFICADOR DO APARELHO',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        deviceId.isEmpty
                            ? 'A preparar aparelho...'
                            : deviceId,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFFFD700),
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Envia este identificador ao administrador.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: loading ? null : _go,
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                const Color(0xFFFFD700),
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(
                              vertical: 18,
                            ),
                          ),
                          child: loading
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 3,
                                  ),
                                )
                              : const Text(
                                  'ENTRAR',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                      if (msg.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Text(
                            msg,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Pressiona OK no comando para entrar.',
                  style: TextStyle(color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
