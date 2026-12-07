// welcome_page.dart - BUILD 234 ANDROID

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard_page.dart';
import 'device_identity.dart';
import 'home_page.dart';
import 'account_page.dart';
import 'language_selector.dart';
import 'l10n/app_localizations.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WState();
}

class _WState extends State<WelcomePage> {
  final supabase = Supabase.instance.client;
  final FocusNode focusNode = FocusNode();

  static const gold = Color(0xFFFFD700);

  String deviceId = '';
  String fixedMac = '';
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

      // Identificacao persistente do Android.
      final hardwareMac = await DeviceIdentity.getFixedMac();

      if (!mounted) return;

      setState(() {
        fixedMac = hardwareMac ?? '';
      });

      if (hardwareMac == null || hardwareMac.isEmpty) {
        setState(() {
          loading = false;
          msg = 'error';
        });
        return;
      }

      // Preservar autenticacao segura do Supabase.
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
        msg = 'loading';
      });

      await _go();
    } catch (_) {
      if (!mounted) return;

      setState(() {
        loading = false;
        msg = 'connectionError';
      });
    }
  }

  Future<void> _go() async {
    if (loading) return;

    if (deviceId.isEmpty || fixedMac.isEmpty) {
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
        // Registar apenas um pedido; nunca autorizar pelo MAC.
        await supabase.rpc(
          'registar_pedido_ativacao',
          params: {'p_mac': fixedMac},
        ).timeout(const Duration(seconds: 20));

        if (!mounted) return;

        setState(() {
          loading = false;
          msg = 'activationPending';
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
          msg = 'error';
        });
        return;
      }

      final navigator = Navigator.of(context);
      final authId = deviceId;
      final hardwareMac = fixedMac;

      if (supabase.auth.currentUser?.id != authId) {
        setState(() {
          deviceId = '';
          loading = false;
          msg = 'retry';
        });
        return;
      }

      navigator.pushReplacement<void, void>(
        MaterialPageRoute<void>(
          builder: (_) => Platform.isAndroid
              ? HomePage(
                  mac: mac,
                  fixedMac: hardwareMac,
                  deviceId: authId,
                  dnsUrl: dns,
                  username: user,
                  password: pass,
                  expireDate: exp,
                  onOpenSection: (homeContext, section) async {
                    await Navigator.of(homeContext).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => DashboardPage(
                          mac: mac,
                          dnsUrl: dns,
                          username: user,
                          password: pass,
                          expireDate: exp,
                          initialSection: section,
                          fromHome: true,
                        ),
                      ),
                    );
                  },
                  onOpenAccount: (homeContext) async {
                    await Navigator.of(homeContext).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => AccountPage(
                          fixedMac: hardwareMac,
                          deviceId: authId,
                          mac: mac,
                          expireDate: exp,
                        ),
                      ),
                    );
                  },
                  onLicenseInvalid: () {
                    // Use the navigator captured before replacing WelcomePage.
                    if (!navigator.mounted) return;
                    navigator.pushAndRemoveUntil<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => const WelcomePage(),
                      ),
                      (_) => false,
                    );
                  },
                )
              : DashboardPage(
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
        msg = 'connectionError';
      });
    }
  }

  Future<void> _copyValue(
    String value,
    String label,
  ) async {
    if (value.isEmpty) return;

    try {
      await Clipboard.setData(
        ClipboardData(text: value),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(label == 'MAC' ? AppLocalizations.of(context).copySuccess : '$label ✓'),
          duration: const Duration(seconds: 2),
          backgroundColor: const Color(0xFF333333),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).error),
        ),
      );
    }
  }

  Widget _copyButton(String label, String value) {
    return OutlinedButton.icon(
      onPressed: value.isEmpty
          ? null
          : () => _copyValue(value, label),
      icon: const Icon(Icons.copy, size: 17),
      label: Text(label == 'MAC' ? AppLocalizations.of(context).copyMac : 'UUID'),
      style: OutlinedButton.styleFrom(
        foregroundColor: gold,
        side: const BorderSide(color: gold),
        padding: const EdgeInsets.symmetric(
          horizontal: 22,
          vertical: 12,
        ),
      ),
    );
  }

  KeyEventResult _onKey(
    FocusNode node,
    KeyEvent event,
  ) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    if (!focusNode.hasPrimaryFocus) {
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
    final isAndroid = Platform.isAndroid;
    final t = AppLocalizations.of(context);
    final message = switch (msg) {
      'loading' => t.loading,
      'connectionError' => t.connectionError,
      'activationPending' => t.activationPending,
      'error' => t.error,
      'retry' => t.retry,
      _ => msg,
    };

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: SafeArea(
        child: Focus(
        focusNode: focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Align(
                  alignment: Alignment.centerRight,
                  child: LanguageSelector(),
                ),
                Image.asset('assets/images/logo.png', height: 100, fit: BoxFit.contain),
                const SizedBox(height: 12),
                const Text(
                  'TvAllStream',
                  style: TextStyle(
                    color: gold,
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                const SizedBox(height: 20),
                Container(
                  width: 550,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1A1A),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      if (isAndroid) ...[
                        Text(
                          t.deviceMac,
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SelectableText(
                          fixedMac.isEmpty
                              ? loading
                                  ? t.loading
                                  : t.error
                              : fixedMac.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: gold,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _copyButton('MAC', fixedMac),
                        const SizedBox(height: 20),
                        const Divider(color: Colors.white24),
                        const SizedBox(height: 20),
                      ],
                      if (isAndroid)
                        Text(t.sendMac, textAlign: TextAlign.center),
                      ExpansionTile(
                        initiallyExpanded: false,
                        title: const Text('UUID'),
                        children: [
                          SelectableText(
                            deviceId.isEmpty ? t.loading : deviceId,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: gold),
                          ),
                          _copyButton('UUID', deviceId),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: loading ? null : _go,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: gold,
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
                              : Text(
                                  t.enter.toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                      if (msg.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(
                            top: 16,
                          ),
                          child: Text(
                            message,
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
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
