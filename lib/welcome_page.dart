// welcome_page.dart - BUILD 252 ANDROID - 6-PAIR DEVICE ID

import 'dart:io';
import 'dart:async';
import 'subscription_service.dart';
import 'active_subscription.dart';
import 'active_subscription_loader.dart';
import 'active_subscription_service.dart';
import 'subscription_selection_storage.dart';
import 'subscriptions_page.dart';
import 'content_cache.dart';
import 'session_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'subscription_owner_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard_page.dart';
import 'device_identity.dart';
import 'home_page.dart';
import 'account_page.dart';
import 'language_selector.dart';
import 'l10n/app_localizations.dart';

class WelcomePage extends StatefulWidget {
  final String? resumeIdentity;
  final String? resumeChannelId;
  final String? resumeDnsUrl;

  const WelcomePage({
    super.key,
    this.resumeIdentity,
    this.resumeChannelId,
    this.resumeDnsUrl,
  });

  @override
  State<WelcomePage> createState() => _WState();
}

class _WState extends State<WelcomePage> {
  final supabase = Supabase.instance.client;
  final FocusNode focusNode = FocusNode();

  static const gold = Color(0xFFF0C778);

  String deviceId = '';
  String fixedMac = '';
  String msg = '';

  Timer? _renewalTimer;
  bool loading = true;
  bool _managingSubscriptions = false;
  bool _suppressResume = false;
  static bool _startupConsumed = false;

  @override
  void initState() {
    super.initState();
    // A new welcome flow must not reuse a previous session cache.
    ContentCache.instance.clear();
    _prepare();
  }

  Future<void> _prepare({bool explicitActivation = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Eliminar credenciais antigas.
      for (final key in ['mac', 'dns', 'username', 'password', 'expire']) {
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

      // Android may register a new installation automatically. SessionGuard
      // still refuses to replace a known or mismatched identity.
      final status = (Platform.isAndroid || explicitActivation)
          ? await SessionGuard.instance.requestActivation()
          : await SessionGuard.instance.ensureSession();
      if (!mounted) return;
      if (status != SessionGuardStatus.ready) {
        setState(() {
          deviceId = '';
          loading = false;
          msg = switch (status) {
            SessionGuardStatus.recoveryRequired => 'sessionRecovery',
            SessionGuardStatus.installationUnknown => 'installationUnknown',
            SessionGuardStatus.identityMismatch => 'identityMismatch',
            _ => 'connectionError',
          };
        });
        _scheduleRetry();
        return;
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

      await _go(confirmRecovery: explicitActivation);
    } catch (_) {
      if (!mounted) return;

      setState(() {
        loading = false;
        msg = 'connectionError';
      });
      _scheduleRetry();
    }
  }

  void _scheduleRetry() {
    _renewalTimer?.cancel();
    if (Platform.isAndroid) return;
    _renewalTimer = Timer(const Duration(seconds: 60), () {
      if (mounted && !loading) unawaited(_go(confirmRecovery: false));
    });
  }

  Future<void> _enter() async {
    if (loading) return;
    _renewalTimer?.cancel();
    setState(() => loading = true);
    await _prepare(explicitActivation: true);

    if (!mounted || loading || _managingSubscriptions) return;

    if ((Platform.isAndroid || Platform.isIOS) &&
        (msg == 'activationPending' ||
            msg == 'subscriptionExpired' ||
            msg == 'connectionError' ||
            msg == 'connectionError')) {
      await _openExpiredSubscriptions();
    }
  }

  Future<void> _go({bool confirmRecovery = true}) async {
    if (loading || _managingSubscriptions) return;
    _renewalTimer?.cancel();

    if (deviceId.isEmpty || fixedMac.isEmpty) {
      setState(() => loading = true);
      await _prepare(explicitActivation: confirmRecovery);
      return;
    }

    setState(() {
      loading = true;
      msg = '';
    });

    try {
      _renewalTimer?.cancel();
      if (supabase.auth.currentUser?.id != deviceId) {
        deviceId = '';
        await _prepare();
        return;
      }
      debugPrint('[TVAllstream][Startup] CHECK_ACTIVATION');
      final state = await const SubscriptionService().check(fixedMac: fixedMac);
      debugPrint('[TVAllstream][Startup] ACTIVATION ${state.status.name}');
      if (!mounted) return;
      if (supabase.auth.currentUser?.id != deviceId) {
        setState(() {
          deviceId = '';
          loading = false;
          msg = 'retry';
        });
        return;
      }
      if (state.status == SubscriptionStatus.expired && !Platform.isAndroid && !Platform.isIOS) {
        setState(() {
          loading = false;
          msg = 'subscriptionExpired';
        });
        _scheduleRetry();
        return;
      }
      if (state.status == SubscriptionStatus.unavailable ||
          state.status == SubscriptionStatus.invalid) {
        setState(() {
          loading = false;
          msg = state.status == SubscriptionStatus.invalid
              ? 'error'
              : 'connectionError';
          if (state.status == SubscriptionStatus.unavailable) deviceId = '';
        });
        if (state.status == SubscriptionStatus.unavailable) _scheduleRetry();
        return;
      }
      var data = await supabase
          .from('mac_users')
          .select('mac_address,dns_url,username,password,expire_date')
          .eq('auth_user_id', deviceId)
          .maybeSingle()
          .timeout(const Duration(seconds: 20));

      if (data == null &&
          Platform.isAndroid &&
          state.status == SubscriptionStatus.expired) {
        final owner = await const SubscriptionOwnerService().find(
          uid: deviceId,
          mac: fixedMac,
        );

        if (owner != null && supabase.auth.currentUser?.id == deviceId) {
          final selected = await const SubscriptionSelectionStorage().read(
            deviceId,
          );

          if (!mounted) return;

          if (selected != null && supabase.auth.currentUser?.id == deviceId) {
            data = {
              'mac_address': owner['mac_address'],
              'expire_date': owner['expire_date'],
              'dns_url': '',
              'username': '',
              'password': '',
            };
          }
        }
      }

      if (!mounted) return;
      if (supabase.auth.currentUser?.id != deviceId) {
        setState(() {
          deviceId = '';
          loading = false;
          msg = 'retry';
        });
        _scheduleRetry();
        return;
      }
      if (data == null) {
        if ((Platform.isAndroid || Platform.isIOS) && state.status == SubscriptionStatus.expired) {
          setState(() {
            loading = false;
            msg = 'subscriptionExpired';
          });
          _scheduleRetry();
          return;
        }

        if (state.status != SubscriptionStatus.unlinked) {
          setState(() {
            loading = false;
            msg = 'connectionError';
          });
          _scheduleRetry();
          return;
        }
        final requestUid = deviceId;
        // Register an unlinked Android session without requiring ENTER.
        // Recovery confirmation remains an explicit user action.
        if (Platform.isAndroid || confirmRecovery) {
          final accepted = await supabase
              .rpc('registar_pedido_ativacao', params: {'p_mac': fixedMac})
              .timeout(const Duration(seconds: 20));
          if (!mounted) return;
          if (supabase.auth.currentUser?.id != requestUid) {
            setState(() {
              deviceId = '';
              loading = false;
              msg = 'retry';
            });
            _scheduleRetry();
            return;
          }
          if (accepted != true) {
            final pending = await supabase
                .rpc('verificar_pedido_ativacao', params: {'p_mac': fixedMac})
                .timeout(const Duration(seconds: 20));
            if (!mounted) return;
            if (supabase.auth.currentUser?.id != requestUid) {
              setState(() {
                deviceId = '';
                loading = false;
                msg = 'retry';
              });
              _scheduleRetry();
              return;
            }
            if (pending != true) {
              debugPrint('[TVAllstream][Activation] REQUEST_NOT_ACCEPTED');
              setState(() {
                loading = false;
                msg = 'retry';
              });
              _scheduleRetry();
              return;
            }
            debugPrint('[TVAllstream][Activation] REQUEST_ALREADY_PENDING');
          } else {
            debugPrint('[TVAllstream][Activation] REQUEST_ACCEPTED');
          }
          if (confirmRecovery) {
            await supabase
                .rpc('confirmar_recuperacao')
                .timeout(const Duration(seconds: 20));
          }
        }
        if (!mounted) return;
        if (!Platform.isAndroid && !confirmRecovery) {
          setState(() {
            loading = false;
            msg = 'installationUnknown';
          });
          _scheduleRetry();
          return;
        }
        if (supabase.auth.currentUser?.id != requestUid) {
          setState(() {
            deviceId = '';
            loading = false;
            msg = 'retry';
          });
          _scheduleRetry();
          return;
        }
        setState(() {
          loading = false;
          msg = 'activationPending';
        });
        _scheduleRetry();
        return;
      }

      if (state.status != SubscriptionStatus.active &&
          !((Platform.isAndroid || Platform.isIOS) && state.status == SubscriptionStatus.expired)) {
        setState(() {
          loading = false;
          msg = 'retry';
        });
        _scheduleRetry();
        return;
      }

      final mac = (data['mac_address'] ?? '').toString();
      final dns = (data['dns_url'] ?? '').toString();
      final user = (data['username'] ?? '').toString();
      final pass = (data['password'] ?? '').toString();
      final exp = (data['expire_date'] ?? '').toString();

      // Never open another device's subscription, even with a valid session.
      if (mac.trim().toLowerCase() != fixedMac.trim().toLowerCase()) {
        setState(() {
          loading = false;
          msg = 'error';
        });
        return;
      }

      if (mac.isEmpty ||
          exp.isEmpty ||
          (!(Platform.isAndroid &&
                  state.status == SubscriptionStatus.expired) &&
              (dns.isEmpty || user.isEmpty || pass.isEmpty))) {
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

      final primarySubscription = ActiveSubscription(
        uid: authId,
        mac: mac,
        dnsUrl: dns,
        username: user,
        password: pass,
        expireDate: exp,
      );

      var activeSubscription = primarySubscription;

      if (Platform.isAndroid || Platform.isIOS) {
        final result = await ActiveSubscriptionLoader().load(
          primary: primarySubscription,
        );

        if (!mounted) return;

        if (supabase.auth.currentUser?.id != authId) {
          setState(() {
            deviceId = '';
            loading = false;
            msg = 'retry';
          });
          _scheduleRetry();
          return;
        }

        debugPrint('[TVAllstream][Startup] SELECTION ${result.status.name}');

        if (result.status == ActiveSubscriptionStatus.invalid) {
          ContentCache.instance.clear();

          setState(() {
            loading = false;
            msg = 'activationPending';
          });

          _scheduleRetry();
          return;
        }

        if (result.status == ActiveSubscriptionStatus.expired) {
          ContentCache.instance.clear();

          setState(() {
            loading = false;
            msg = 'subscriptionExpired';
          });

          _scheduleRetry();
          return;
        }

        if (result.status == ActiveSubscriptionStatus.unavailable) {
          setState(() {
            loading = false;
            msg = 'connectionError';
          });
          _scheduleRetry();
          return;
        }

        if (result.status == ActiveSubscriptionStatus.active &&
            result.subscription != null) {
          activeSubscription = result.subscription!;
        } else {
          if (!primarySubscription.dateValid) {
            setState(() {
              loading = false;
              msg = 'retry';
            });
            _scheduleRetry();
            return;
          }

          await const SubscriptionSelectionStorage().selectPrimary(authId);

          if (!mounted) return;

          if (supabase.auth.currentUser?.id != authId) {
            setState(() {
              deviceId = '';
              loading = false;
              msg = 'retry';
            });
            _scheduleRetry();
            return;
          }

          activeSubscription = primarySubscription;
          ContentCache.instance.clear();
        }
      }

      if ((Platform.isAndroid || Platform.isIOS) && activeSubscription.isPrimary) {
        final provider = await const SubscriptionService().checkProvider(
          fixedMac: hardwareMac,
        );

        if (!mounted) return;

        if (supabase.auth.currentUser?.id != authId) {
          setState(() {
            loading = false;
            msg = 'connectionError';
          });
          return;
        }

        if (provider.status != ProviderStatus.active) {
          ContentCache.instance.clear();

          setState(() {
            loading = false;
            msg =
                provider.status == ProviderStatus.expired ||
                    provider.status == ProviderStatus.rejected
                ? 'subscriptionExpired'
                : 'connectionError';
          });

          return;
        }
      }

      // Consume the saved channel only on the first authorized app entry.
      String? startupChannelId;
      if ((Platform.isAndroid || Platform.isIOS) && !_startupConsumed) {
        try {
          final prefs = await SharedPreferences.getInstance();
          startupChannelId = prefs.getString(
            activeSubscription.identity.lastLiveKey,
          );
          if (startupChannelId?.isEmpty == true) startupChannelId = null;
        } catch (_) {
          /* Local preferences unavailable. */
        }
      }
      if (!mounted) return;
      if (supabase.auth.currentUser?.id != authId) {
        setState(() {
          deviceId = '';
          loading = false;
          msg = 'retry';
        });
        _scheduleRetry();
        return;
      }

      if ((Platform.isAndroid || Platform.isIOS) && widget.resumeIdentity != null) {
        startupChannelId =
            widget.resumeIdentity ==
                    activeSubscription.identity.cacheIdentity &&
                widget.resumeDnsUrl == activeSubscription.dnsUrl
            ? widget.resumeChannelId
            : null;

        if (startupChannelId?.isEmpty == true) {
          startupChannelId = null;
        }
      }

      if (_suppressResume) {
        startupChannelId = null;
      }

      // Configure only after the subscription and identity checks.
      ContentCache.instance.configure(
        identity: activeSubscription.identity.cacheIdentity,
        dns: activeSubscription.dnsUrl,
        username: activeSubscription.username,
        password: activeSubscription.password,
      );

      if (Platform.isAndroid || Platform.isIOS) {
        bool startupAuthorized() =>
            mounted &&
            supabase.auth.currentUser?.id == authId &&
            activeSubscription.dateValid;

        final loaded = await ContentCache.instance.refreshAll(
          authorized: startupAuthorized,
          onProgress: (section, status) {
            debugPrint('[TVAllstream][Startup] $section ${status.name}');
          },
        );

        if (!mounted) return;

        if (!loaded || !startupAuthorized()) {
          ContentCache.instance.clear();

          setState(() {
            loading = false;
            msg = 'connectionError';
          });

          _scheduleRetry();
          return;
        }

        final current = activeSubscription.isPrimary
            ? await supabase
                  .from('mac_users')
                  .select('mac_address,dns_url,username,password,expire_date')
                  .eq('auth_user_id', authId)
                  .maybeSingle()
                  .timeout(const Duration(seconds: 15))
            : await const SubscriptionOwnerService().find(
                uid: authId,
                mac: hardwareMac,
              );

        if (!mounted) return;

        if (!startupAuthorized() ||
            current == null ||
            current['mac_address'] != mac ||
            (activeSubscription.isPrimary &&
                (current['dns_url'] != dns ||
                    current['username'] != user ||
                    current['password'] != pass ||
                    current['expire_date'] != exp))) {
          ContentCache.instance.clear();

          setState(() {
            loading = false;
            msg = 'retry';
          });

          _scheduleRetry();
          return;
        }

        if (!activeSubscription.isPrimary) {
          final status = await const ActiveSubscriptionService().check(
            activeSubscription,
          );

          if (!mounted) return;

          if (!startupAuthorized() ||
              status != ActiveSubscriptionStatus.active) {
            ContentCache.instance.clear();

            setState(() {
              loading = false;
              msg = 'retry';
            });

            _scheduleRetry();
            return;
          }
        }

        _startupConsumed = true;
      }

      navigator.pushReplacement<void, void>(
        MaterialPageRoute<void>(
          builder: (_) => (Platform.isAndroid || Platform.isIOS)
              ? HomePage(
                  mac: mac,
                  fixedMac: hardwareMac,
                  deviceId: authId,
                  dnsUrl: activeSubscription.dnsUrl,
                  username: activeSubscription.username,
                  password: activeSubscription.password,
                  expireDate: activeSubscription.expireDate,
                  activeSubscription: activeSubscription,
                  autoOpenLive: startupChannelId != null,
                  onOpenSection: (homeContext, section) async {
                    final restoreId = section == 'live'
                        ? startupChannelId
                        : null;
                    startupChannelId = null;
                    await Navigator.of(homeContext).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => DashboardPage(
                          mac: mac,
                          dnsUrl: activeSubscription.dnsUrl,
                          username: activeSubscription.username,
                          password: activeSubscription.password,
                          expireDate: activeSubscription.expireDate,
                          subscriptionId: activeSubscription.subscriptionId,
                          subscriptionRevision: activeSubscription.revision,
                          initialSection: section,
                          fromHome: true,
                          startupChannelId: restoreId,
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
                          expireDate: activeSubscription.expireDate,
                        ),
                      ),
                    );
                  },
                  onLicenseInvalid: () {
                    ContentCache.instance.clear();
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
    } catch (error) {
      debugPrint('[TVAllstream][Startup] ERROR ${error.runtimeType}');

      if (error is PostgrestException) {
        debugPrint('[TVAllstream][Startup] RPC_CODE ${error.code}');
      }

      if (!mounted) return;

      setState(() {
        deviceId = '';
        loading = false;
        msg = 'connectionError';
      });
      _scheduleRetry();
    }
  }

  Future<void> _openExpiredSubscriptions() async {
    if (!mounted || loading || _managingSubscriptions) return;

    final uid = supabase.auth.currentUser?.id;

    if (uid == null || uid != deviceId) return;

    _renewalTimer?.cancel();

    setState(() => _managingSubscriptions = true);

    try {
      final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(builder: (_) => const SubscriptionsPage()),
      );

      if (changed == true) {
        _suppressResume = true;
      }
    } finally {
      if (mounted) {
        setState(() => _managingSubscriptions = false);
        _renewalTimer?.cancel();
      }
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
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
      if (!loading) _enter();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _renewalTimer?.cancel();
    focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAndroid = Platform.isAndroid;
    final t = AppLocalizations.of(context);

    final expiredMessage = switch (Localizations.localeOf(
      context,
    ).languageCode) {
      'pt' =>
        'A sua subscrição expirou. Contacte o administrador para renovar.',
      'es' =>
        'Su suscripción ha vencido. Contacte con el administrador para renovar.',
      'fr' =>
        'Votre abonnement a expiré. Contactez votre administrateur pour renouveler.',
      'de' =>
        'Ihr Abonnement ist abgelaufen. Wenden Sie sich zur Verlängerung an den Administrator.',
      'it' =>
        'Il suo abbonamento è scaduto. Contatti l’amministratore per il rinnovo.',
      'nl' =>
        'Uw abonnement is verlopen. Neem contact op met de beheerder om te verlengen.',
      _ =>
        'Your subscription has expired. Contact your administrator to renew.',
    };
    final sessionMessage = switch (Localizations.localeOf(
      context,
    ).languageCode) {
      'pt' =>
        'Sessão indisponível. Tente novamente ou contacte o administrador. A identidade não será substituída automaticamente.',
      'es' =>
        'Sesión no disponible. Inténtelo de nuevo o contacte con el administrador.',
      'fr' =>
        'Session indisponible. Réessayez ou contactez votre administrateur.',
      'de' =>
        'Sitzung nicht verfügbar. Versuchen Sie es erneut oder kontaktieren Sie den Administrator.',
      'it' => 'Sessione non disponibile. Riprovi o contatti l’amministratore.',
      'nl' =>
        'Sessie niet beschikbaar. Probeer opnieuw of neem contact op met de beheerder.',
      _ => 'Session unavailable. Retry or contact your administrator.',
    };
    final message = switch (msg) {
      'installationUnknown' => t.sendMac,
      'sessionRecovery' || 'identityMismatch' => sessionMessage,
      'subscriptionExpired' => expiredMessage,
      'loading' => t.loading,
      'connectionError' => t.connectionError,
      'activationPending' => t.activationPending,
      'error' => t.error,
      'retry' => t.retry,
      _ => msg,
    };

    return Scaffold(
      backgroundColor: const Color(0xFF080808),
      body: SafeArea(
        child: Focus(
          focusNode: focusNode,
          autofocus: true,
          onKeyEvent: _onKey,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 480;
              final gap = compact ? 6.0 : 10.0;
              return Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 16 : 24,
                    vertical: gap,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              children: [
                                const Align(
                                  alignment: Alignment.centerRight,
                                  child: LanguageSelector(),
                                ),
                                Image.asset(
                                  'assets/images/logo.png',
                                  height: compact ? 40 : 64,
                                  fit: BoxFit.contain,
                                ),
                                Text(
                                  'TvAllStream',
                                  style: TextStyle(
                                    color: gold,
                                    fontSize: compact ? 24 : 30,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(height: gap),
                                Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.all(compact ? 10 : 16),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF171717),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Column(
                                    children: [
                                      if (isAndroid || Platform.isIOS) ...[
                                        Text(
                                          t.deviceMac,
                                          style: const TextStyle(
                                            color: Colors.grey,
                                            fontSize: 12,
                                          ),
                                        ),
                                        SizedBox(height: gap),
                                        Text(
                                          fixedMac.isEmpty
                                              ? (loading ? t.loading : t.error)
                                              : fixedMac.toUpperCase(),
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: gold,
                                            fontSize: compact ? 20 : 24,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        SizedBox(height: gap),
                                        if (![
                                          'subscriptionExpired',
                                          'sessionRecovery',
                                          'installationUnknown',
                                          'identityMismatch',
                                          'connectionError',
                                        ].contains(msg))
                                          Text(
                                            t.sendMac,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 13,
                                            ),
                                          ),
                                        const SizedBox(height: 4),
                                        const Text(
                                          'http://tvallstream.com',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: gold,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                      if (msg.isNotEmpty) ...[
                                        SizedBox(height: gap),
                                        Text(
                                          message,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: msg == 'subscriptionExpired'
                                                ? Colors.redAccent
                                                : Colors.white70,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        SizedBox(height: gap),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: (loading || _managingSubscriptions)
                                ? null
                                : _enter,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: gold,
                              foregroundColor: Colors.black,
                              padding: EdgeInsets.symmetric(
                                vertical: compact ? 10 : 14,
                              ),
                            ),
                            child: loading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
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
