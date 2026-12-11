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
    if (Platform.isAndroid) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);

      MediaKit.ensureInitialized();
    }

    await languageController.load();

    // BUILD 245 - Restore LIVE stream preferences.
    try {
      await StreamSettings.instance.load();
    } catch (_) {
      debugPrint('[TVAllstream] STREAM_SETTINGS_ERROR');
    }

    // BUILD 245 - Restore parental protection.
    // Protected playback must remain blocked if loading fails.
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
        builder: (context, child) => Platform.isAndroid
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

  bool _expired = false;
  bool _renewed = false;

  String? _uid;

  // Existing device identity for the expired screen.
  String? _fixedMac;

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

          setState(() {
            _expired = false;
            _fixedMac = null;
          });

          unawaited(_check());
        }
      },
      onError: (Object _) {
        debugPrint('[TVAllstream] AUTH_EVENT_ERROR');
      },
    );

    // Subscription verification through Supabase only.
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

  void _setExpired(bool value) {
    if (!mounted) return;

    if (value) {
      _clear();
    }

    if (_expired != value) {
      setState(() {
        _expired = value;
      });
    }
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

      // Supabase is the subscription authority.
      // No periodic IPTV provider authentication request.
      final result = await _service.check(
        fixedMac: mac,
      );

      if (!current()) return;

      if (result.status == SubscriptionStatus.expired) {
        // Reuse the exact MAC validated by SubscriptionService.
        // Never generate a new device identity.
        _clear();

        if (!_expired || _fixedMac != mac) {
          setState(() {
            _fixedMac = mac;
            _expired = true;
          });
        }

        return;
      }

      if (result.status != SubscriptionStatus.active) {
        if (result.status == SubscriptionStatus.unlinked ||
            result.status == SubscriptionStatus.invalid) {
          _setExpired(false);
        }

        // A temporary communication failure is not
        // proof of expiration or renewal.
        _clear();
        return;
      }

      // Renewal confirmed by Supabase.
      // Never wait for the IPTV provider to respond.
      if (_expired) {
        _clear();

        setState(() {
          _expired = false;
          _renewed = true;
        });

        _hide = Timer(
          const Duration(seconds: 10),
          _clear,
        );

        return;
      }

      if (_renewed) return;

      final days = result.daysRemaining;

      if (days == null || days < 0 || days > 3) {
        _clear();
        return;
      }

      // Display the expiration notice once per day.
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
      // Never expose credentials or interrupt playback
      // because of a subscription notice failure.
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
