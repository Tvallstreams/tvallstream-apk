// main.dart - BUILD 245 ANDROID

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'welcome_page.dart';
import 'secure_session_storage.dart';
import 'language_controller.dart';
import 'l10n/app_localizations.dart';
import 'device_identity.dart';
import 'subscription_service.dart';
import 'subscription_overlay.dart';
import 'stream_settings.dart';
import 'parental_control.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const supabaseUrl =
      'https://ihzzgtkavmkrvgsxshhy.supabase.co';

  const supabaseKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  try {
    if (Platform.isAndroid || Platform.isIOS) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);

      MediaKit.ensureInitialized();
    }

    await languageController.load();

    try {
      await StreamSettings.instance.load();
    } catch (_) {
      debugPrint('[TVAllstream] STREAM_SETTINGS_ERROR');
    }

    try {
      await ParentalControl.instance.load();
    } catch (_) {
      debugPrint('[TVAllstream] PARENTAL_SETTINGS_ERROR');
    }

    if (supabaseKey.isEmpty) {
      throw StateError('Configuracao em falta');
    }

    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseKey,
      authOptions: FlutterAuthClientOptions(
        localStorage: SecureSessionStorage(),
        autoRefreshToken: true,
      ),
    );

    runApp(const TvAllStreamApp());
  } catch (_) {
    debugPrint('[TVAllstream] INITIALIZATION_ERROR');

    runApp(const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Color(0xFF0A0A0A),
        body: Center(
          child: Text(
            'Unable to initialize TVAllstream.',
            style: TextStyle(
              color: Colors.redAccent,
              fontSize: 18,
            ),
          ),
        ),
      ),
    ));
  }
}

class TvAllStreamApp extends StatelessWidget {
  const TvAllStreamApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: languageController,
      builder: (context, child) => MaterialApp(
        title: 'TvAllStream',
        debugShowCheckedModeBanner: false,
        locale: languageController.locale,
        localizationsDelegates:
            AppLocalizations.localizationsDelegates,
        supportedLocales:
            AppLocalizations.supportedLocales,
        theme: ThemeData(
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFFFD700),
            brightness: Brightness.dark,
          ),
          scaffoldBackgroundColor:
              const Color(0xFF0A0A0A),
        ),
        builder: (context, child) => (Platform.isAndroid || Platform.isIOS)
            ? _SubscriptionNotices(
                child: child ?? const SizedBox.shrink(),
              )
            : child ?? const SizedBox.shrink(),
        home: const WelcomePage(),
      ),
    );
  }
}

class _SubscriptionNotices extends StatefulWidget {
  final Widget child;

  const _SubscriptionNotices({
    required this.child,
  });

  @override
  State<_SubscriptionNotices> createState() =>
      _SubscriptionNoticesState();
}

class _SubscriptionNoticesState
    extends State<_SubscriptionNotices>
    with WidgetsBindingObserver {

  final _service = const SubscriptionService();
  final _shown = <String>{};

  Timer? _poll;
  Timer? _hide;
  StreamSubscription<AuthState>? _auth;

  bool _busy = false;
  bool _foreground = true;

  int _generation = 0;
  int? _days;

  // Independent subscription authorities.
  bool _supabaseExpired = false;
  bool _providerExpired = false;

  bool get _expired =>
      _supabaseExpired || _providerExpired;

  bool _renewed = false;

  String? _uid;
  String? _fixedMac;

  final Stopwatch _providerClock = Stopwatch();

  bool _providerChecked = false;

  static const _providerInterval =
      Duration(minutes: 5);

  static const _expiredProviderInterval =
      Duration(seconds: 60);

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _uid = Supabase.instance.client.auth.currentUser?.id;

    _auth = Supabase.instance.client.auth
        .onAuthStateChange.listen(
      (event) {
        if (!mounted) return;

        final uid =
            Supabase.instance.client.auth.currentUser?.id;

        if (uid != _uid) {
          _uid = uid;
          _generation++;

          _clear();

          _providerChecked = false;
          _providerClock
            ..stop()
            ..reset();

          setState(() {
            _supabaseExpired = false;
            _providerExpired = false;
            _fixedMac = null;
          });

          unawaited(_check());
        }
      },
      onError: (Object _) {
        debugPrint('[TVAllstream] AUTH_EVENT_ERROR');
      },
    );

    _poll = Timer.periodic(
      const Duration(seconds: 60),
      (_) => unawaited(_check()),
    );

    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_check()),
    );
  }

  void _clear() {
    _hide?.cancel();
    _hide = null;

    if (mounted && (_days != null || _renewed)) {
      setState(() {
        _days = null;
        _renewed = false;
      });
    }
  }

  void _showRenewed() {
    if (!mounted || _expired) return;

    _clear();

    setState(() {
      _renewed = true;
    });

    _hide = Timer(
      const Duration(seconds: 10),
      _clear,
    );
  }

  bool get _providerDue {
    if (!_providerChecked) return true;

    final interval = _providerExpired
        ? _expiredProviderInterval
        : _providerInterval;

    return _providerClock.elapsed >= interval;
  }

  @override
  void didChangeAppLifecycleState(
    AppLifecycleState state,
  ) {
    _foreground = state == AppLifecycleState.resumed;

    if (!_foreground) {
      _generation++;
      _clear();
    } else {
      _providerChecked = false;
      unawaited(_check());
    }
  }

  Future<void> _check() async {
    if (!mounted ||
        !_foreground ||
        _busy ||
        _uid == null) {
      return;
    }

    _busy = true;

    final uid = _uid;
    final generation = _generation;

    bool current() =>
        mounted &&
        _foreground &&
        generation == _generation &&
        Supabase.instance.client.auth.currentUser?.id ==
            uid;

    try {
      final mac = await DeviceIdentity.getFixedMac();

      if (!current() || mac == null || mac.isEmpty) {
        return;
      }

      final result = await _service.check(
        fixedMac: mac,
      );

      if (!current()) return;

      final wasExpired = _expired;
      final wasSupabaseExpired = _supabaseExpired;

      // Supabase remains the device/license authority.
      if (result.status == SubscriptionStatus.unlinked ||
          result.status == SubscriptionStatus.invalid) {

        _clear();

        _providerChecked = false;
        _providerClock
          ..stop()
          ..reset();

        setState(() {
          _supabaseExpired = false;
          _providerExpired = false;
          _fixedMac = null;
        });

        return;
      }

      // Communication errors never prove renewal.
      if (result.status == SubscriptionStatus.unavailable) {
        _clear();
        return;
      }

      if (result.status == SubscriptionStatus.expired) {
        _clear();

        setState(() {
          _fixedMac = mac;
          _supabaseExpired = true;
        });

        return;
      }

      if (result.status != SubscriptionStatus.active) {
        return;
      }

      // Verify IPTV independently.
      // A Supabase renewal also forces a fresh provider check.
      if (_providerDue || wasSupabaseExpired) {
        _providerChecked = true;

        _providerClock
          ..reset()
          ..start();

        final provider = await _service.checkProvider(
          fixedMac: mac,
        );

        if (!current()) return;

        // Revalidate the Supabase association after
        // the asynchronous provider request.
        final latest = await _service.check(
          fixedMac: mac,
        );

        if (!current()) return;

        if (latest.status == SubscriptionStatus.expired) {
          _clear();

          setState(() {
            _fixedMac = mac;
            _supabaseExpired = true;
          });

          return;
        }

        if (latest.status == SubscriptionStatus.unlinked ||
            latest.status == SubscriptionStatus.invalid) {
          _clear();

          _providerChecked = false;

          setState(() {
            _supabaseExpired = false;
            _providerExpired = false;
            _fixedMac = null;
          });

          return;
        }

        if (latest.status != SubscriptionStatus.active) {
          _clear();
          return;
        }

        if (provider.status == ProviderStatus.expired) {
          _clear();

          setState(() {
            _fixedMac = mac;
            _supabaseExpired = false;
            _providerExpired = true;
          });

          return;
        }

        if (provider.status == ProviderStatus.active) {
          setState(() {
            _providerExpired = false;
            _supabaseExpired = false;
          });
        } else {
          // HTTP errors, rejected credentials and
          // unavailable responses do not prove renewal.
          // Preserve any confirmed IPTV expiration.
          setState(() {
            _supabaseExpired = false;
          });
        }
      } else {
        if (_supabaseExpired) {
          setState(() {
            _supabaseExpired = false;
          });
        }
      }

      if (_expired) {
        _clear();
        return;
      }

      if (wasExpired) {
        _showRenewed();
        return;
      }

      if (_renewed) return;

      final days = result.daysRemaining;

      if (days == null || days < 0 || days > 3) {
        _clear();
        return;
      }

      // Existing daily expiration warning.
      final today = DateTime.now();

      final dayKey =
          '${today.year}-${today.month}-${today.day}';

      final key =
          'subscription_notice_v2_${uid}_${mac.toLowerCase()}_$dayKey';

      final prefs = await SharedPreferences.getInstance();

      if (!current() ||
          _shown.contains(key) ||
          prefs.getBool(key) == true) {
        return;
      }

      _shown.add(key);

      _hide?.cancel();

      setState(() {
        _days = days;
      });

      _hide = Timer(
        const Duration(seconds: 10),
        _clear,
      );

      await prefs.setBool(key, true);

    } catch (_) {
      debugPrint(
        '[TVAllstream] SUBSCRIPTION_CHECK_ERROR',
      );
    } finally {
      _busy = false;

      if (mounted &&
          _foreground &&
          generation != _generation) {
        unawaited(_check());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _poll?.cancel();
    _hide?.cancel();
    _auth?.cancel();
    _providerClock.stop();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SubscriptionOverlay(
      warningDays: _days,
      expired: _expired,
      renewed: _renewed,
      fixedMac: _fixedMac,
      child: widget.child,
    );
  }
}
