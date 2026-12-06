// home_page.dart - BUILD 228 WINDOWS
// Pagina principal TVAllstream.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HomePage extends StatefulWidget {
  final String mac;
  final String fixedMac;
  final String deviceId;
  final String dnsUrl;
  final String username;
  final String password;
  final String expireDate;

  final Future<void> Function(
    BuildContext context,
    String section,
  ) onOpenSection;

  final Future<void> Function(
    BuildContext context,
  ) onOpenAccount;

  final VoidCallback onLicenseInvalid;

  const HomePage({
    super.key,
    required this.mac,
    required this.fixedMac,
    required this.deviceId,
    required this.dnsUrl,
    required this.username,
    required this.password,
    required this.expireDate,
    required this.onOpenSection,
    required this.onOpenAccount,
    required this.onLicenseInvalid,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const gold = Color(0xFFFFD700);
  static const darkGold = Color(0xFF92752D);
  static const background = Color(0xFF0A0A0A);

  Timer? _clockTimer;
  Timer? _licenseTimer;

  DateTime _now = DateTime.now();

  bool _checking = false;
  bool _authorized = false;
  bool _leaving = false;
  bool _opening = false;

  @override
  void initState() {
    super.initState();

    _clockTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (mounted) {
          setState(() => _now = DateTime.now());
        }
      },
    );

    _licenseTimer = Timer.periodic(
      const Duration(seconds: 60),
      (_) => _checkLicense(),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkLicense();
    });
  }

  String _two(int value) {
    return value.toString().padLeft(2, '0');
  }

  String get _clock {
    return '${_two(_now.hour)}:${_two(_now.minute)}'
        ' | ${_two(_now.day)}/${_two(_now.month)}'
        '/${_now.year}';
  }

  String get _expiry {
    final date = DateTime.tryParse(widget.expireDate);

    if (date == null) {
      return widget.expireDate;
    }

    return '${_two(date.day)}/${_two(date.month)}'
        '/${date.year}';
  }

  void _invalidateLicense() {
    if (!mounted || _leaving) return;

    _leaving = true;
    _authorized = false;

    _licenseTimer?.cancel();

    widget.onLicenseInvalid();
  }

  Future<bool> _checkLicense() async {
    if (_checking || _leaving || !mounted) {
      return false;
    }

    setState(() => _checking = true);

    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser?.id;

      if (uid == null || uid != widget.deviceId) {
        _invalidateLicense();
        return false;
      }

      final row = await client
          .from('mac_users')
          .select(
            'mac_address,dns_url,username,'
            'password,expire_date',
          )
          .eq('auth_user_id', uid)
          .maybeSingle()
          .timeout(const Duration(seconds: 15));

      if (!mounted || _leaving) return false;

      if (row == null ||
          row['mac_address'] != widget.mac ||
          row['dns_url'] != widget.dnsUrl ||
          row['username'] != widget.username ||
          row['password'] != widget.password ||
          row['expire_date'] != widget.expireDate) {
        _invalidateLicense();
        return false;
      }

      setState(() => _authorized = true);

      return true;
    } catch (_) {
      if (mounted) {
        _invalidateLicense();
      }

      return false;
    } finally {
      if (mounted && !_leaving) {
        setState(() => _checking = false);
      }
    }
  }

  Future<void> _openSection(String section) async {
    if (_opening || _checking || _leaving) return;

    setState(() => _opening = true);

    try {
      final allowed = await _checkLicense();

      if (!mounted || !allowed || _leaving) return;

      await widget.onOpenSection(context, section);
    } finally {
      if (mounted && !_leaving) {
        setState(() => _opening = false);
      }
    }
  }

  Future<void> _openAccount() async {
    if (_opening || _checking || _leaving) return;

    setState(() => _opening = true);

    try {
      final allowed = await _checkLicense();

      if (!mounted || !allowed || _leaving) return;

      await widget.onOpenAccount(context);
    } finally {
      if (mounted && !_leaving) {
        setState(() => _opening = false);
      }
    }
  }

  Future<void> _reload() async {
    if (_opening || _checking || _leaving) return;

    final allowed = await _checkLicense();

    if (!mounted || !allowed || _leaving) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Licenca atualizada. Os conteudos '
          'serao carregados ao abrir uma secao.',
        ),
        duration: Duration(seconds: 3),
      ),
    );
  }

  Future<void> _exit() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          title: const Text(
            'Sair do TVAllstream?',
            style: TextStyle(color: gold),
          ),
          content: const Text(
            'A tua ativacao sera preservada.',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('CANCELAR'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: gold,
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('SAIR'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      exit(0);
    }
  }

  Widget _menuButton({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    required bool large,
    bool autofocus = false,
  }) {
    return SizedBox(
      height: large ? 190 : 78,
      child: ElevatedButton(
        autofocus: autofocus,
        onPressed: onPressed,
        style: ButtonStyle(
          elevation: const WidgetStatePropertyAll(0),
          foregroundColor:
              const WidgetStatePropertyAll(gold),
          backgroundColor:
              WidgetStateProperty.resolveWith<Color>(
            (states) {
              if (states.contains(WidgetState.disabled)) {
                return const Color(0xFF181818);
              }

              if (states.contains(WidgetState.focused) ||
                  states.contains(WidgetState.hovered)) {
                return const Color(0xFF92752D);
              }

              return const Color(0xFF25200F);
            },
          ),
          side: WidgetStateProperty.resolveWith<BorderSide>(
            (states) {
              final selected =
                  states.contains(WidgetState.focused) ||
                  states.contains(WidgetState.hovered);

              return BorderSide(
                color: selected ? Colors.white : darkGold,
                width: selected ? 2.5 : 1,
              );
            },
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
          ),
        ),
        child: large
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 70,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 30,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _licenseTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled =
        _authorized && !_checking && !_opening && !_leaving;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < 750;

            return SingleChildScrollView(
              padding: EdgeInsets.all(narrow ? 16 : 40),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 1200,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.live_tv,
                            color: gold,
                            size: 48,
                          ),
                          const SizedBox(width: 16),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'TvAllStream',
                                  style: TextStyle(
                                    color: gold,
                                    fontSize: 32,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'BUILD 228 WINDOWS',
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            _clock,
                            style: TextStyle(
                              color: gold,
                              fontSize: narrow ? 12 : 18,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 45),

                      GridView.count(
                        crossAxisCount: narrow ? 1 : 3,
                        shrinkWrap: true,
                        physics:
                            const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 20,
                        mainAxisSpacing: 20,
                        mainAxisExtent: 190,
                        children: [
                          _menuButton(
                            label: 'LIVE TV',
                            icon: Icons.live_tv,
                            large: true,
                            autofocus: true,
                            onPressed: enabled
                                ? () => _openSection('live')
                                : null,
                          ),
                          _menuButton(
                            label: 'FILMES',
                            icon: Icons.movie_outlined,
                            large: true,
                            onPressed: enabled
                                ? () => _openSection('vod')
                                : null,
                          ),
                          _menuButton(
                            label: 'SERIES',
                            icon: Icons.video_library_outlined,
                            large: true,
                            onPressed: enabled
                                ? () => _openSection('series')
                                : null,
                          ),
                        ],
                      ),

                      const SizedBox(height: 25),

                      GridView.count(
                        crossAxisCount: narrow ? 1 : 3,
                        shrinkWrap: true,
                        physics:
                            const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 20,
                        mainAxisSpacing: 12,
                        mainAxisExtent: 78,
                        children: [
                          _menuButton(
                            label: 'RECARREGAR',
                            icon: Icons.refresh,
                            large: false,
                            onPressed: enabled ? _reload : null,
                          ),
                          _menuButton(
                            label: 'CONTA',
                            icon: Icons.person,
                            large: false,
                            onPressed:
                                enabled ? _openAccount : null,
                          ),
                          _menuButton(
                            label: 'SAIR',
                            icon: Icons.logout,
                            large: false,
                            onPressed: _exit,
                          ),
                        ],
                      ),

                      const SizedBox(height: 35),

                      const Divider(color: darkGold),

                      const SizedBox(height: 12),

                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 30,
                        runSpacing: 12,
                        children: [
                          Text(
                            'Validade: $_expiry',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            _checking
                                ? 'A verificar licenca...'
                                : _authorized
                                    ? 'APARELHO ATIVADO'
                                    : 'A aguardar autorizacao',
                            style: TextStyle(
                              color: _authorized
                                  ? Colors.greenAccent
                                  : gold,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
