// home_page.dart - BUILD 266 WINDOWS GOLD (visual only)
// Pagina principal TVAllstream.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'language_selector.dart';
import 'samsung_menu_icons.dart';
import 'l10n/app_localizations.dart';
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
  static const gold = Color(0xFFF0C778);
  static const darkGold = Color(0xFFB48B4A);
  static const background = Color(0xFF080808);
  static const focusGold = Color(0xFFFFDF88);
  static const focusText = Color(0xFFFFE0A0);
  static const panel = Color(0xFF171717);
  static const focusedPanel = Color(0xFF24211B);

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

  String _clock(BuildContext context) {
    final local = MaterialLocalizations.of(context);
    final time = local.formatTimeOfDay(
      TimeOfDay.fromDateTime(_now),
      alwaysUse24HourFormat: MediaQuery.of(context).alwaysUse24HourFormat,
    );
    return '$time | ${local.formatCompactDate(_now)}';
  }

  String _expiry(BuildContext context) {
    final date = DateTime.tryParse(widget.expireDate);
    return date == null ? widget.expireDate :
        MaterialLocalizations.of(context).formatCompactDate(date);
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
      SnackBar(
        content: Text(AppLocalizations.of(context).activated),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _exit() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext);
        return AlertDialog(
          backgroundColor: panel,
          title: Text(
            l10n.exitConfirm,
            style: const TextStyle(color: gold),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: Text(l10n.cancel),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: gold,
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: Text(l10n.exit),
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
    required String icon,
    required VoidCallback? onPressed,
    required bool large,
    bool autofocus = false,
    required bool compact,
  }) {
    bool highlighted(Set<WidgetState> states) =>
        !states.contains(WidgetState.disabled) &&
        (states.contains(WidgetState.focused) ||
         states.contains(WidgetState.hovered));

    Widget image(double size) => Builder(
      builder: (context) => Image.memory(
        SamsungMenuIcons.bytes(icon),
        width: size,
        height: size,
        fit: BoxFit.contain,
        color: DefaultTextStyle.of(context).style.color ?? gold,
        colorBlendMode: BlendMode.srcIn,
        excludeFromSemantics: true,
      ),
    );

    return SizedBox(
      height: double.infinity,
      child: ElevatedButton(
        autofocus: autofocus,
        onPressed: onPressed,
        style: ButtonStyle(
          elevation: WidgetStateProperty.resolveWith<double>(
            (states) => highlighted(states) ? 7 : 0),
          shadowColor: const WidgetStatePropertyAll(Color(0xA6FFC743)),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          padding: WidgetStatePropertyAll(EdgeInsets.symmetric(
            horizontal: compact ? 6 : 16, vertical: 4)),
          foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.disabled)) return const Color(0xFF94908A);
            return highlighted(states) ? focusText : gold;
          }),
          backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.disabled)) return const Color(0xFF141414);
            return highlighted(states) ? focusedPanel : panel;
          }),
          overlayColor: const WidgetStatePropertyAll(Color(0x12F0C778)),
          side: WidgetStateProperty.resolveWith<BorderSide>((states) {
            if (states.contains(WidgetState.disabled)) {
              return const BorderSide(color: Color(0xFF554A36));
            }
            return BorderSide(
              color: highlighted(states) ? focusGold : darkGold,
              width: highlighted(states) ? 3 : 1.4,
            );
          }),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(compact ? 10 : 14),
          )),
        ),
        child: LayoutBuilder(builder: (context, size) {
          final iconSize = large
              ? (size.maxHeight * .50).clamp(32.0, 132.0).toDouble()
              : (size.maxHeight * .52).clamp(18.0, 48.0).toDouble();
          final labelSize = large
              ? (size.maxHeight * .15).clamp(13.0, 32.0).toDouble()
              : (size.maxHeight * .27).clamp(11.0, 20.0).toDouble();
          final text = Text(label, maxLines: 1, textAlign: TextAlign.center,
            style: TextStyle(fontSize: labelSize, fontWeight: FontWeight.bold));
          return large
              ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  image(iconSize),
                  SizedBox(height: compact ? 4 : 12),
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: text)),
                ])
              : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  image(iconSize.clamp(0.0, size.maxWidth * .32).toDouble()),
                  SizedBox(width: compact ? 4 : 8),
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: text)),
                ]);
        }),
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
    final l10n = AppLocalizations.of(context);
    final enabled =
        _authorized && !_checking && !_opening && !_leaving;

    return Scaffold(
      backgroundColor: background,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -.2), radius: .85,
            colors: [Color(0xFF171717), Color(0xFF0B0B0B), Color(0xFF070707)],
            stops: [0, .62, 1],
          ),
        ),
        child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < 750;
            final columns = constraints.maxWidth < 420 ? 1 : 3;
            final margin = narrow ? 12.0 : 32.0;
            final mainHeight = narrow ? 125.0 :
                (constraints.maxHeight * .34).clamp(150.0, 300.0).toDouble();
            final secondaryHeight = narrow ? 52.0 : 78.0;

            return SingleChildScrollView(
              padding: EdgeInsets.all(margin),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1440),
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 20,
                        runSpacing: 12,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset('assets/images/logo.png',
                                width: narrow ? 44 : 64,
                                height: narrow ? 44 : 64,
                                fit: BoxFit.contain),
                              SizedBox(width: narrow ? 8 : 16),
                              Flexible(child: Text('TVAllstream',
                                maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: gold,
                                  fontSize: narrow ? 22 : 34,
                                  fontWeight: FontWeight.bold))),
                            ],
                          ),
                          Wrap(
                            spacing: 16,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(_clock(context),
                                style: TextStyle(color: gold,
                                  fontSize: narrow ? 14 : 18)),
                              const LanguageSelector(),
                            ],
                          ),
                        ],
                      ),
                      ),
                      SizedBox(height: narrow ? 16 : 36),

                      GridView.count(
                        crossAxisCount: columns,
                        shrinkWrap: true,
                        physics:
                            const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: narrow ? 8 : 16,
                        mainAxisSpacing: 20,
                        mainAxisExtent: mainHeight,
                        children: [
                          _menuButton(
                            label: l10n.liveTv.toUpperCase(),
                            icon: 'live',
                            compact: narrow,
                            large: true,
                            autofocus: true,
                            onPressed: enabled
                                ? () => _openSection('live')
                                : null,
                          ),
                          _menuButton(
                            label: l10n.movies.toUpperCase(),
                            icon: 'movies',
                            compact: narrow,
                            large: true,
                            onPressed: enabled
                                ? () => _openSection('vod')
                                : null,
                          ),
                          _menuButton(
                            label: l10n.series.toUpperCase(),
                            icon: 'series',
                            compact: narrow,
                            large: true,
                            onPressed: enabled
                                ? () => _openSection('series')
                                : null,
                          ),
                        ],
                      ),

                      SizedBox(height: narrow ? 12 : 25),

                      GridView.count(
                        crossAxisCount: columns,
                        shrinkWrap: true,
                        physics:
                            const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: narrow ? 8 : 16,
                        mainAxisSpacing: 12,
                        mainAxisExtent: secondaryHeight,
                        children: [
                          _menuButton(
                            label: l10n.reload.toUpperCase(),
                            icon: 'reload',
                            compact: narrow,
                            large: false,
                            onPressed: enabled ? _reload : null,
                          ),
                          _menuButton(
                            label: l10n.account.toUpperCase(),
                            icon: 'account',
                            compact: narrow,
                            large: false,
                            onPressed:
                                enabled ? _openAccount : null,
                          ),
                          _menuButton(
                            label: l10n.exit.toUpperCase(),
                            icon: 'exit',
                            compact: narrow,
                            large: false,
                            onPressed: _exit,
                          ),
                        ],
                      ),

                      SizedBox(height: narrow ? 16 : 35),

                      const Divider(color: darkGold),

                      const SizedBox(height: 12),

                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 30,
                        runSpacing: 12,
                        children: [
                          Text(
                            '${l10n.expiry}: ${_expiry(context)}',
                            style: const TextStyle(
                              color: Color(0xFFBFB8AA),
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            _checking
                                ? l10n.loading
                                : _authorized
                                    ? l10n.activated
                                    : l10n.activationPending,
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
      ),
    );
  }
}
