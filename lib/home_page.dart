// home_page.dart - BUILD 245 ANDROID
// Pagina principal TVAllstream.

import 'dart:async';
import 'package:intl/intl.dart';
import 'content_cache.dart';
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'settings_page.dart';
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
  final bool autoOpenLive;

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
    this.autoOpenLive = false,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  static const gold = Color(0xFFFFD700);
  static const darkGold = Color(0xFF92752D);
  static const background = Color(0xFF0A0A0A);

  Timer? _clockTimer;
  Timer? _licenseTimer;

  DateTime _now = DateTime.now();

  bool _checking = false;
  bool _connectionFailed = false;
  bool _authorized = false;
  bool _leaving = false;
  bool _opening = false;
  bool _exitDialogOpen = false;
  bool _reloading = false;
  final _progress = <String, ContentRefreshStatus>{};
  final _cache = ContentCache.instance;

  bool get _dateValid {
    final date = DateTime.tryParse(widget.expireDate);
    final now = DateTime.now();
    return date != null && !DateTime(date.year, date.month, date.day)
        .isBefore(DateTime(now.year, now.month, now.day));
  }

  bool get _reloadAuthorized => mounted && !_leaving && _authorized &&
      _dateValid && Supabase.instance.client.auth.currentUser?.id == widget.deviceId;

  Future<void> _reload() async {
    if (_reloading || _opening || _checking || _leaving) return;
    setState(() { _reloading = true; _progress.clear(); });
    try {
      if (!await _checkLicense() || !_reloadAuthorized) return;
      _cache.configure(identity: '${widget.deviceId}:${widget.mac}',
          dns: widget.dnsUrl, username: widget.username, password: widget.password);
      final success = await _cache.refreshAll(
        authorized: () => _reloadAuthorized,
        onProgress: (section, status) {
          if (mounted && !_leaving) setState(() => _progress[section] = status);
        },
      );
      if (!_reloadAuthorized) return;
      final t = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        success ? '${t.reload}: 100%' : '${t.reload}: ${t.error}',
      )));
    } finally {
      if (mounted && !_leaving) setState(() => _reloading = false);
    }
  }

  Widget _reloadProgress(AppLocalizations t) {
    final labels = {'live': t.liveTv, 'vod': t.movies, 'series': t.series};
    return Column(children: [
      for (final entry in labels.entries)
        Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [
          Expanded(child: Text(entry.value)),
          if (_progress[entry.key] == ContentRefreshStatus.loading)
            const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: gold, strokeWidth: 2))
          else if (_progress[entry.key] == ContentRefreshStatus.completed)
            const Icon(Icons.check_circle, color: Colors.greenAccent)
          else if (_progress[entry.key] == ContentRefreshStatus.failed)
            const Icon(Icons.error_outline, color: Colors.redAccent)
          else const Icon(Icons.schedule, color: Colors.grey),
        ])),
    ]);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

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
      if (!mounted) return;
      if (widget.autoOpenLive) {
        _openSection('live');
      } else {
        _checkLicense();
      }
    });
  }

  String _settingsLabel(BuildContext context) => switch (
      Localizations.localeOf(context).languageCode) {
    'pt' => 'CONFIGURAÇÕES',
    'es' => 'CONFIGURACIÓN',
    'fr' => 'PARAMÈTRES',
    'de' => 'EINSTELLUNGEN',
    'it' => 'IMPOSTAZIONI',
    'nl' => 'INSTELLINGEN',
    _ => 'SETTINGS',
  };

  String _clock(BuildContext context) {
    final local = MaterialLocalizations.of(context);
    final time = local.formatTimeOfDay(
      TimeOfDay.fromDateTime(_now),
      alwaysUse24HourFormat: MediaQuery.of(context).alwaysUse24HourFormat,
    );
    return '$time | ${DateFormat('dd/MM/yyyy').format(_now)}';
  }

  String _expiry(BuildContext context) {
    final date = DateTime.tryParse(widget.expireDate);
    return date == null ? widget.expireDate :
        DateFormat('dd/MM/yyyy').format(date);
  }

  void _invalidateLicense() {
    if (!mounted || _leaving) return;

    _leaving = true;
    _authorized = false;
    _cache.clear();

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

      if (uid == null || uid != widget.deviceId || !_dateValid) {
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
      if (client.auth.currentUser?.id != uid) {
        _invalidateLicense();
        return false;
      }

      if (row == null ||
          row['mac_address'] != widget.mac ||
          row['dns_url'] != widget.dnsUrl ||
          row['username'] != widget.username ||
          row['password'] != widget.password ||
          row['expire_date'] != widget.expireDate) {
        _invalidateLicense();
        return false;
      }

      setState(() { _authorized = true; _connectionFailed = false; });

      return true;
    } catch (_) {
      if (mounted && !_leaving) {
        setState(() { _authorized = false; _connectionFailed = true; });
      }

      return false;
    } finally {
      if (mounted && !_leaving) {
        setState(() => _checking = false);
      }
    }
  }

  Future<void> _openSection(String section) async {
    if (_opening || _checking || _leaving || _reloading) return;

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
    if (_opening || _checking || _leaving || _reloading) return;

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

  Future<void> _openSettings() async {
    if (!mounted || _opening || _checking || _leaving || _reloading ||
        ModalRoute.of(context)?.isCurrent != true) return;

    setState(() => _opening = true);
    try {
      await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => const SettingsPage(),
      ));
    } finally {
      if (mounted && !_leaving) {
        setState(() => _opening = false);
      }
    }
  }

  Future<void> _exit() async {
    if (!mounted || _leaving || _opening || _reloading || _exitDialogOpen ||
        ModalRoute.of(context)?.isCurrent != true) return;
    _exitDialogOpen = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          final l10n = AppLocalizations.of(dialogContext);
          return AlertDialog(
            backgroundColor: const Color(0xFF1A1A1A),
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

      if (confirmed == true && mounted && !_leaving &&
          ModalRoute.of(context)?.isCurrent == true) {
        await SystemNavigator.pop();
      }
    } finally {
      _exitDialogOpen = false;
    }
  }

  Widget _menuButton({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    required bool large,
    bool autofocus = false,
    required bool compact,
  }) {
    return SizedBox(
      height: double.infinity,
      child: ElevatedButton(
        autofocus: autofocus,
        onPressed: onPressed,
        style: ButtonStyle(
          elevation: const WidgetStatePropertyAll(0),
          padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: compact ? 6 : 16, vertical: 4)),
          foregroundColor:
              WidgetStateProperty.resolveWith<Color>((states) {
                if (states.contains(WidgetState.disabled)) return Colors.grey;
                return states.contains(WidgetState.focused) || states.contains(WidgetState.hovered)
                    ? Colors.black : gold;
              }),
          backgroundColor:
              WidgetStateProperty.resolveWith<Color>(
            (states) {
              if (states.contains(WidgetState.disabled)) {
                return const Color(0xFF181818);
              }

              if (states.contains(WidgetState.focused) ||
                  states.contains(WidgetState.hovered)) {
                return gold;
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
                    size: compact ? 36 : 70,
                  ),
                  SizedBox(height: compact ? 6 : 18),
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: compact ? 15 : 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ))),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: compact ? 20 : 30,
                  ),
                  SizedBox(width: compact ? 4 : 10),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: compact ? 12 : 16,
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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !_leaving) {
      unawaited(_checkLicense());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    _licenseTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final enabled =
        _authorized && !_checking && !_opening && !_leaving && !_reloading;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _exit();
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false): _exit,
          const SingleActivator(LogicalKeyboardKey.goBack, includeRepeats: false): _exit,
        },
        child: Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < 850 || constraints.maxHeight < 550;
            final columns = constraints.maxWidth >= 420 ? 3 : 2;
            final landscape = constraints.maxWidth > constraints.maxHeight && columns == 3;
            final margin = landscape ? (constraints.maxWidth * 0.035).clamp(16.0, 48.0).toDouble() : (narrow ? 10.0 : 40.0);
            final usableHeight = constraints.maxHeight - margin * 2;
            final mainHeight = landscape ? (usableHeight * 0.38).clamp(108.0, 360.0).toDouble() : (narrow ? 108.0 : 190.0);
            final secondaryHeight = landscape ? (usableHeight * 0.19).clamp(52.0, 150.0).toDouble() : (narrow ? 52.0 : 78.0);

            return SingleChildScrollView(
              padding: EdgeInsets.all(margin),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: landscape ? usableHeight.clamp(0.0, double.infinity).toDouble() : 0,
                    maxWidth: landscape ? constraints.maxWidth : 1200,
                  ),
                  child: Column(
                    mainAxisAlignment: landscape ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 20,
                        runSpacing: 12,
                        children: [
                          Image.asset(
                            'assets/images/logo.png',
                            width: narrow ? 52 : 115,
                            height: narrow ? 52 : 115,
                            fit: BoxFit.contain,
                          ),
                          Wrap(
                            spacing: 16,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(_clock(context),
                                style: TextStyle(color: gold,
                                  fontSize: narrow ? 14 : 18)),
                            ],
                          ),
                        ],
                      ),
                      ),
                      SizedBox(height: narrow ? 10 : 45),

                      GridView.count(
                        crossAxisCount: columns,
                        shrinkWrap: true,
                        physics:
                            const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: narrow ? 8 : 20,
                        mainAxisSpacing: 20,
                        mainAxisExtent: mainHeight,
                        children: [
                          _menuButton(
                            label: l10n.liveTv.toUpperCase(),
                            icon: Icons.live_tv,
                            large: true,
                             compact: narrow,
                            autofocus: enabled,
                            onPressed: enabled
                                ? () => _openSection('live')
                                : null,
                          ),
                          _menuButton(
                            label: l10n.movies.toUpperCase(),
                            icon: Icons.movie_outlined,
                            large: true,
                             compact: narrow,
                            onPressed: enabled
                                ? () => _openSection('vod')
                                : null,
                          ),
                          _menuButton(
                            label: l10n.series.toUpperCase(),
                            icon: Icons.video_library_outlined,
                            large: true,
                             compact: narrow,
                            onPressed: enabled
                                ? () => _openSection('series')
                                : null,
                          ),
                        ],
                      ),

                      SizedBox(height: narrow ? 8 : 25),

                      GridView.count(
                        crossAxisCount: landscape ? 4 : 2,
                        shrinkWrap: true,
                        physics:
                            const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: narrow ? 8 : 20,
                        mainAxisSpacing: 12,
                        mainAxisExtent: secondaryHeight,
                        children: [

                          _menuButton(
                            label: l10n.reload.toUpperCase(),
                            icon: Icons.refresh,
                            large: false,
                            compact: narrow,
                            onPressed: enabled ? _reload : null,
                          ),
                          _menuButton(
                            label: l10n.account.toUpperCase(),
                            icon: Icons.person,
                            large: false,
                             compact: narrow,
                            onPressed:
                                enabled ? _openAccount : null,
                          ),
                          _menuButton(
                            label: _settingsLabel(context),
                            icon: Icons.settings,
                            large: false,
                            compact: narrow,
                            onPressed: !_opening && !_checking && !_leaving && !_reloading
                                ? _openSettings : null,
                          ),
                          _menuButton(
                            label: l10n.exit.toUpperCase(),
                            icon: Icons.logout,
                            large: false,
                             compact: narrow,
                            onPressed: _reloading ? null : _exit,
                          ),
                        ],
                      ),

                      SizedBox(height: narrow ? 8 : 35),

                      if (_reloading) _reloadProgress(l10n),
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
                              color: Colors.white70,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            _checking
                                ? l10n.loading
                                : _connectionFailed
                                    ? l10n.connectionError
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
      ),
    );
  }
}
