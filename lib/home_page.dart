// home_page.dart - BUILD 263 ANDROID GOLD DESIGN TEST
// Pagina principal TVAllstream.

import 'dart:async';
import 'package:intl/intl.dart';
import 'content_cache.dart';
import 'active_subscription.dart';
import 'active_subscription_service.dart';
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'settings_page.dart';
import 'samsung_menu_icons.dart';
import 'l10n/app_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'subscription_owner_service.dart';

class HomePage extends StatefulWidget {
  final String mac;
  final String fixedMac;
  final String deviceId;
  final String dnsUrl;
  final String username;
  final String password;
  final String expireDate;
  final ActiveSubscription? activeSubscription;

  final Future<void> Function(BuildContext context, String section)
  onOpenSection;

  final Future<void> Function(BuildContext context) onOpenAccount;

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
    this.activeSubscription,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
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
  bool _connectionFailed = false;
  bool _authorized = false;
  bool _leaving = false;
  bool _opening = false;
  bool _exitDialogOpen = false;
  bool _reloading = false;
  final _progress = <String, ContentRefreshStatus>{};
  final _cache = ContentCache.instance;

  ActiveSubscription get _activeSubscription =>
      widget.activeSubscription ??
      ActiveSubscription(
        uid: widget.deviceId,
        mac: widget.mac,
        dnsUrl: widget.dnsUrl,
        username: widget.username,
        password: widget.password,
        expireDate: widget.expireDate,
      );

  bool get _reloadAuthorized =>
      mounted &&
      !_leaving &&
      _authorized &&
      _activeSubscription.dateValid &&
      Supabase.instance.client.auth.currentUser?.id == widget.deviceId;

  Future<void> _reload() async {
    if (_reloading || _opening || _checking || _leaving) return;
    setState(() {
      _reloading = true;
      _progress.clear();
    });
    try {
      if (!await _checkLicense() || !_reloadAuthorized) return;
      final active = _activeSubscription;

      _cache.configure(
        identity: active.identity.cacheIdentity,
        dns: active.dnsUrl,
        username: active.username,
        password: active.password,
      );
      final success = await _cache.refreshAll(
        authorized: () => _reloadAuthorized,
        onProgress: (section, status) {
          if (mounted && !_leaving) setState(() => _progress[section] = status);
        },
      );
      if (!_reloadAuthorized) return;
      final t = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success ? '${t.reload}: 100%' : '${t.reload}: ${t.error}',
          ),
        ),
      );
    } finally {
      if (mounted && !_leaving) setState(() => _reloading = false);
    }
  }

  Widget _reloadProgress(AppLocalizations t) {
    final labels = {'live': t.liveTv, 'vod': t.movies, 'series': t.series};
    return Column(
      children: [
        for (final entry in labels.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Expanded(child: Text(entry.value)),
                if (_progress[entry.key] == ContentRefreshStatus.loading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      color: gold,
                      strokeWidth: 2,
                    ),
                  )
                else if (_progress[entry.key] == ContentRefreshStatus.completed)
                  const Icon(Icons.check_circle, color: Colors.greenAccent)
                else if (_progress[entry.key] == ContentRefreshStatus.failed)
                  const Icon(Icons.error_outline, color: Colors.redAccent)
                else
                  const Icon(Icons.schedule, color: Colors.grey),
              ],
            ),
          ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });

    _licenseTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (!mounted || _leaving || _opening) return;

      if (ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      _checkLicense();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.autoOpenLive) {
        _openSection('live');
      } else {
        _checkLicense();
      }
    });
  }

  String _settingsLabel(BuildContext context) =>
      switch (Localizations.localeOf(context).languageCode) {
        'pt' =>
          Localizations.localeOf(context).countryCode == 'BR'
              ? 'CONFIGURAÇÕES'
              : 'DEFINIÇÕES',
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
    final date = DateTime.tryParse(_activeSubscription.expireDate);
    return date == null
        ? _activeSubscription.expireDate
        : DateFormat('dd/MM/yyyy').format(date);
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

      if (uid == null ||
          uid != widget.deviceId ||
          !_activeSubscription.dateValid) {
        _invalidateLicense();
        return false;
      }

      final row = _activeSubscription.isPrimary
          ? await client
                .from('mac_users')
                .select(
                  'mac_address,dns_url,username,'
                  'password,expire_date',
                )
                .eq('auth_user_id', uid)
                .maybeSingle()
                .timeout(const Duration(seconds: 15))
          : await const SubscriptionOwnerService().find(
              uid: uid,
              mac: widget.fixedMac,
            );

      if (!mounted || _leaving) return false;
      if (client.auth.currentUser?.id != uid) {
        _invalidateLicense();
        return false;
      }

      if (row == null ||
          row['mac_address'] != widget.mac ||
          (_activeSubscription.isPrimary &&
              (row['dns_url'] != widget.dnsUrl ||
                  row['username'] != widget.username ||
                  row['password'] != widget.password ||
                  row['expire_date'] != widget.expireDate))) {
        _invalidateLicense();
        return false;
      }

      final active = _activeSubscription;

      if (!active.isPrimary) {
        final status = await const ActiveSubscriptionService().check(active);

        if (!mounted || _leaving) return false;

        if (client.auth.currentUser?.id != uid) {
          _invalidateLicense();
          return false;
        }

        if (status == ActiveSubscriptionStatus.unavailable) {
          _cache.clear();

          setState(() {
            _authorized = false;
            _connectionFailed = true;
          });

          return false;
        }

        if (status != ActiveSubscriptionStatus.active) {
          _invalidateLicense();
          return false;
        }
      }

      setState(() {
        _authorized = true;
        _connectionFailed = false;
      });

      return true;
    } catch (_) {
      if (mounted && !_leaving) {
        setState(() {
          _authorized = false;
          _connectionFailed = true;
        });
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
    if (!mounted ||
        _opening ||
        _checking ||
        _leaving ||
        _reloading ||
        ModalRoute.of(context)?.isCurrent != true)
      return;

    setState(() => _opening = true);
    try {
      final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(builder: (_) => const SettingsPage()),
      );

      if (!mounted || _leaving) return;

      if (changed == true) {
        _leaving = true;
        _authorized = false;
        _cache.clear();
        widget.onLicenseInvalid();
        return;
      }
    } finally {
      if (mounted && !_leaving) {
        setState(() => _opening = false);
      }
    }
  }

  Future<void> _exit() async {
    if (!mounted ||
        _leaving ||
        _opening ||
        _reloading ||
        _exitDialogOpen ||
        ModalRoute.of(context)?.isCurrent != true)
      return;
    _exitDialogOpen = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          final l10n = AppLocalizations.of(dialogContext);
          return AlertDialog(
            backgroundColor: panel,
            title: Text(l10n.exitConfirm, style: const TextStyle(color: gold)),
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

      if (confirmed == true &&
          mounted &&
          !_leaving &&
          ModalRoute.of(context)?.isCurrent == true) {
        await SystemNavigator.pop();
      }
    } finally {
      _exitDialogOpen = false;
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
            (states) => highlighted(states) ? 7 : 0,
          ),
          shadowColor: const WidgetStatePropertyAll(Color(0xA6FFC743)),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          padding: WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: compact ? 6 : 16, vertical: 4),
          ),
          foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.disabled))
              return const Color(0xFF94908A);
            return highlighted(states) ? focusText : gold;
          }),
          backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.disabled))
              return const Color(0xFF141414);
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
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(compact ? 10 : 14),
            ),
          ),
        ),
        child: LayoutBuilder(
          builder: (context, size) {
            final iconSize = large
                ? (size.maxHeight * .50).clamp(32.0, 132.0).toDouble()
                : (size.maxHeight * .52).clamp(18.0, 48.0).toDouble();
            final labelSize = large
                ? (size.maxHeight * .15).clamp(13.0, 32.0).toDouble()
                : (size.maxHeight * .27).clamp(11.0, 20.0).toDouble();
            final text = Text(
              label,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: labelSize,
                fontWeight: FontWeight.bold,
              ),
            );
            return large
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      image(iconSize),
                      SizedBox(height: compact ? 4 : 12),
                      Flexible(
                        child: FittedBox(fit: BoxFit.scaleDown, child: text),
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      image(
                        iconSize.clamp(0.0, size.maxWidth * .32).toDouble(),
                      ),
                      SizedBox(width: compact ? 4 : 8),
                      Flexible(
                        child: FittedBox(fit: BoxFit.scaleDown, child: text),
                      ),
                    ],
                  );
          },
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
          const SingleActivator(
            LogicalKeyboardKey.escape,
            includeRepeats: false,
          ): _exit,
          const SingleActivator(
            LogicalKeyboardKey.goBack,
            includeRepeats: false,
          ): _exit,
        },
        child: Scaffold(
          backgroundColor: background,
          body: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -.2),
                radius: .85,
                colors: [
                  Color(0xFF171717),
                  Color(0xFF0B0B0B),
                  Color(0xFF070707),
                ],
                stops: [0, .62, 1],
              ),
            ),
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final narrow =
                      constraints.maxWidth < 850 || constraints.maxHeight < 550;
                  final columns = constraints.maxWidth >= 420 ? 3 : 2;
                  final landscape =
                      constraints.maxWidth > constraints.maxHeight &&
                      columns == 3;
                  final margin = landscape
                      ? (constraints.maxWidth * 0.035)
                            .clamp(16.0, 48.0)
                            .toDouble()
                      : (narrow ? 10.0 : 40.0);
                  final usableHeight = constraints.maxHeight - margin * 2;
                  final mainHeight = landscape
                      ? (usableHeight * 0.40).clamp(108.0, 360.0).toDouble()
                      : (narrow ? 108.0 : 190.0);
                  final secondaryHeight = landscape
                      ? (usableHeight * 0.135).clamp(52.0, 120.0).toDouble()
                      : (narrow ? 52.0 : 78.0);

                  return SingleChildScrollView(
                    padding: EdgeInsets.all(margin),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: landscape
                              ? usableHeight
                                    .clamp(0.0, double.infinity)
                                    .toDouble()
                              : 0,
                          maxWidth: landscape ? constraints.maxWidth : 1200,
                        ),
                        child: Column(
                          mainAxisAlignment: landscape
                              ? MainAxisAlignment.spaceBetween
                              : MainAxisAlignment.start,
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
                                      Image.asset(
                                        'assets/images/logo.png',
                                        width: narrow ? 44 : 70,
                                        height: narrow ? 44 : 70,
                                        fit: BoxFit.contain,
                                      ),
                                      SizedBox(width: narrow ? 10 : 16),
                                      Flexible(
                                        child: Text(
                                          'TVAllstream',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: gold,
                                            fontSize: narrow ? 25 : 38,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Wrap(
                                    spacing: 16,
                                    runSpacing: 10,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        _clock(context),
                                        style: TextStyle(
                                          color: gold,
                                          fontSize: narrow ? 14 : 18,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: narrow ? 10 : 45),

                            GridView.count(
                              crossAxisCount: columns,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisSpacing: narrow ? 8 : 20,
                              mainAxisSpacing: 20,
                              mainAxisExtent: mainHeight,
                              children: [
                                _menuButton(
                                  label: l10n.liveTv.toUpperCase(),
                                  icon: 'live',
                                  large: true,
                                  compact: narrow,
                                  autofocus: enabled,
                                  onPressed: enabled
                                      ? () => _openSection('live')
                                      : null,
                                ),
                                _menuButton(
                                  label: l10n.movies.toUpperCase(),
                                  icon: 'movies',
                                  large: true,
                                  compact: narrow,
                                  onPressed: enabled
                                      ? () => _openSection('vod')
                                      : null,
                                ),
                                _menuButton(
                                  label: l10n.series.toUpperCase(),
                                  icon: 'series',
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
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisSpacing: narrow ? 8 : 20,
                              mainAxisSpacing: 12,
                              mainAxisExtent: secondaryHeight,
                              children: [
                                _menuButton(
                                  label: l10n.reload.toUpperCase(),
                                  icon: 'reload',
                                  large: false,
                                  compact: narrow,
                                  onPressed: enabled ? _reload : null,
                                ),
                                _menuButton(
                                  label: l10n.account.toUpperCase(),
                                  icon: 'account',
                                  large: false,
                                  compact: narrow,
                                  onPressed: enabled ? _openAccount : null,
                                ),
                                _menuButton(
                                  label: _settingsLabel(context),
                                  icon: 'settings',
                                  large: false,
                                  compact: narrow,
                                  onPressed:
                                      !_opening &&
                                          !_checking &&
                                          !_leaving &&
                                          !_reloading
                                      ? _openSettings
                                      : null,
                                ),
                                _menuButton(
                                  label: l10n.exit.toUpperCase(),
                                  icon: 'exit',
                                  large: false,
                                  compact: narrow,
                                  onPressed: _reloading ? null : _exit,
                                ),
                              ],
                            ),

                            SizedBox(height: narrow ? 8 : 35),

                            if (_reloading) _reloadProgress(l10n),
                            const Divider(color: Color(0xFFB38B47)),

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
      ),
    );
  }
}
