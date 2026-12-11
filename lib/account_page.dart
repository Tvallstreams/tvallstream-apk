
// account_page.dart - BUILD 245 ANDROID

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'l10n/app_localizations.dart';
import 'subscription_service.dart';

class AccountPage extends StatefulWidget {
  final String fixedMac;
  final String deviceId;
  final String mac;
  final String expireDate;

  const AccountPage({
    super.key,
    required this.fixedMac,
    required this.deviceId,
    required this.mac,
    required this.expireDate,
  });

  @override
  State<AccountPage> createState() =>
      _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  static const gold = Color(0xFFFFD700);

  SubscriptionState? _state;
  ProviderSubscriptionState? _provider;
  Timer? _timer;
  bool _checking = false;

  @override
  void initState() {
    super.initState();

    _refresh();

    _timer = Timer.periodic(
      const Duration(seconds: 60),
      (_) => _refresh(),
    );
  }

  Future<void> _refresh() async {
    if (_checking || !mounted) return;

    _checking = true;

    try {
      final client = Supabase.instance.client;

      final result =
          client.auth.currentUser?.id == widget.deviceId
              ? await const SubscriptionService().check(
                  fixedMac: widget.fixedMac,
                )
              : const SubscriptionState(
                  SubscriptionStatus.invalid,
                );

      if (!mounted) return;
      final provider = result.status == SubscriptionStatus.active &&
              client.auth.currentUser?.id == widget.deviceId
          ? await const SubscriptionService().checkProvider(
              fixedMac: widget.fixedMac,
            )
          : null;
      if (!mounted) return;
      final sameUser = client.auth.currentUser?.id == widget.deviceId;
      setState(() {
        _state = sameUser ? result : const SubscriptionState(
          SubscriptionStatus.invalid,
        );
        _provider = sameUser ? provider : null;
      });
    } finally {
      _checking = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  List<String> _labels(Locale locale) {
    switch (locale.languageCode) {
      case 'pt':
        return [
          'Subscrição ativa',
          'Subscrição expirada',
          'Estado por confirmar',
          'Acesso recusado',
        ];

      case 'es':
        return [
          'Suscripción activa',
          'Suscripción vencida',
          'Estado por confirmar',
          'Acceso rechazado',
        ];

      case 'fr':
        return [
          'Abonnement actif',
          'Abonnement expiré',
          'État à confirmer',
          'Accès refusé',
        ];

      case 'de':
        return [
          'Abonnement aktiv',
          'Abonnement abgelaufen',
          'Status unbestätigt',
          'Zugriff verweigert',
        ];

      case 'it':
        return [
          'Abbonamento attivo',
          'Abbonamento scaduto',
          'Stato da confermare',
          'Accesso negato',
        ];

      case 'nl':
        return [
          'Abonnement actief',
          'Abonnement verlopen',
          'Status onbevestigd',
          'Toegang geweigerd',
        ];

      default:
        return [
          'Subscription active',
          'Subscription expired',
          'Status unconfirmed',
          'Subscription rejected',
        ];
    }
  }

  void _goHome() {
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final status = _state?.status;

    final linked = status == SubscriptionStatus.active ||
        status == SubscriptionStatus.expired;
    final active = status == SubscriptionStatus.active &&
        _provider?.status == ProviderStatus.active;
    final expired = status == SubscriptionStatus.expired ||
        (status == SubscriptionStatus.active &&
            _provider?.status == ProviderStatus.expired);
    final rejected = status == SubscriptionStatus.active &&
        _provider?.status == ProviderStatus.rejected;

    final labels = _labels(
      Localizations.localeOf(context),
    );

    final date = DateTime.tryParse(
      _state?.expiry ?? '',
    );

    // Consistent date format across all languages.
    final expiry = date == null
        ? '—'
        : DateFormat('dd/MM/yyyy').format(date);

    final association = linked
        ? t.activated
        : status == SubscriptionStatus.unlinked
            ? t.activationPending
            : status == SubscriptionStatus.invalid
                ? t.error
                : status == null
                    ? t.loading
                    : t.connectionError;

    final subscription = active
        ? labels[0]
        : expired
            ? labels[1]
            : rejected
                ? labels[3]
                : labels[2];

    final statusColor = active
        ? Colors.greenAccent
        : (expired || rejected)
            ? Colors.redAccent
            : gold;

    final fixedMac = widget.fixedMac.trim();

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(
          LogicalKeyboardKey.escape,
        ): _goHome,

        const SingleActivator(
          LogicalKeyboardKey.goBack,
        ): _goHome,
      },

      child: Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),

        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final height = constraints.maxHeight;

              final compact = height < 520;
              final veryCompact = height < 380;

              final gap = veryCompact
                  ? 4.0
                  : compact
                      ? 8.0
                      : 14.0;

              final logoSize = veryCompact
                  ? 38.0
                  : compact
                      ? 52.0
                      : 80.0;

              final horizontalPadding =
                  constraints.maxWidth < 600
                      ? 12.0
                      : 24.0;

              return Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: veryCompact ? 2 : 6,
                ),

                child: FocusTraversalGroup(
                  child: Column(
                    children: [
                      // Fixed top navigation.
                      Row(
                        children: [
                          TextButton.icon(
                            onPressed: _goHome,

                            icon: const Icon(
                              Icons.arrow_back,
                              size: 20,
                            ),

                            label: Text(
                              t.home.toUpperCase(),
                            ),

                            style: TextButton.styleFrom(
                              foregroundColor: gold,
                              padding:
                                  const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                            ),
                          ),

                          const SizedBox(width: 8),

                          const Expanded(
                            child: Text(
                              'TVAllstream',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: gold,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const Divider(
                        color: Color(0xFF333333),
                        height: 8,
                      ),

                      // Only the account information
                      // is allowed to scroll.
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.symmetric(
                              vertical: gap,
                            ),

                            child: ConstrainedBox(
                              constraints:
                                  const BoxConstraints(
                                maxWidth: 580,
                              ),

                              child: Column(
                                mainAxisSize:
                                    MainAxisSize.min,

                                children: [
                                  Image.asset(
                                    'assets/images/logo.png',
                                    width: logoSize,
                                    height: logoSize,
                                    fit: BoxFit.contain,
                                  ),

                                  SizedBox(height: gap),

                                  Text(
                                    t.myAccount.toUpperCase(),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: gold,
                                      fontSize:
                                          compact ? 19 : 24,
                                      fontWeight:
                                          FontWeight.bold,
                                    ),
                                  ),

                                  const SizedBox(height: 4),

                                  Text(
                                    association,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: linked
                                          ? Colors.greenAccent
                                          : gold,
                                      fontSize:
                                          compact ? 13 : 15,
                                      fontWeight:
                                          FontWeight.bold,
                                    ),
                                  ),

                                  SizedBox(height: gap),

                                  Container(
                                    width: double.infinity,

                                    padding: EdgeInsets.all(
                                      veryCompact
                                          ? 8
                                          : compact
                                              ? 12
                                              : 18,
                                    ),

                                    decoration: BoxDecoration(
                                      color:
                                          const Color(0xFF1A1A1A),

                                      borderRadius:
                                          BorderRadius.circular(
                                        14,
                                      ),

                                      border: Border.all(
                                        color: const Color(
                                          0xFF665522,
                                        ),
                                      ),
                                    ),

                                    child: Column(
                                      mainAxisSize:
                                          MainAxisSize.min,

                                      children: [
                                        Text(
                                          t.deviceMac,
                                          style:
                                              const TextStyle(
                                            color: Colors.grey,
                                            fontSize: 12,
                                          ),
                                        ),

                                        const SizedBox(
                                          height: 5,
                                        ),

                                        FittedBox(
                                          fit: BoxFit.scaleDown,

                                          child: Text(
                                            fixedMac.isEmpty
                                                ? '—'
                                                : fixedMac
                                                    .toUpperCase(),

                                            textAlign:
                                                TextAlign.center,

                                            style: TextStyle(
                                              color: gold,
                                              fontSize: compact
                                                  ? 19
                                                  : 23,
                                              fontWeight:
                                                  FontWeight.bold,
                                              letterSpacing: 1,
                                            ),
                                          ),
                                        ),

                                        SizedBox(height: gap),

                                        const Divider(
                                          color: Colors.white24,
                                          height: 8,
                                        ),

                                        SizedBox(height: gap),

                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.calendar_month,
                                              color: gold,
                                              size: 20,
                                            ),

                                            const SizedBox(
                                              width: 8,
                                            ),

                                            Expanded(
                                              child: Text(
                                                t.expiry,

                                                style:
                                                    const TextStyle(
                                                  color:
                                                      Colors.white70,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ),

                                            Flexible(
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,

                                                child: Text(
                                                  expiry,

                                                  textAlign:
                                                      TextAlign.right,

                                                  style:
                                                      const TextStyle(
                                                    color: gold,
                                                    fontSize: 17,
                                                    fontWeight:
                                                        FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),

                                        SizedBox(height: gap),

                                        Text(
                                          subscription,

                                          textAlign:
                                              TextAlign.center,

                                          style: TextStyle(
                                            color: statusColor,
                                            fontSize:
                                                compact ? 13 : 15,
                                            fontWeight:
                                                FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Fixed bottom HOME button.
                      // Always outside the scrollable content.
                      Padding(
                        padding: EdgeInsets.only(
                          top: gap,
                          bottom: veryCompact ? 2 : 6,
                        ),

                        child: ConstrainedBox(
                          constraints:
                              const BoxConstraints(
                            maxWidth: 580,
                          ),

                          child: SizedBox(
                            width: double.infinity,
                            height: veryCompact ? 38 : 46,

                            child: ElevatedButton.icon(
                              autofocus: true,
                              onPressed: _goHome,

                              icon: const Icon(
                                Icons.home,
                                size: 21,
                              ),

                              label: Text(
                                t.home.toUpperCase(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),

                              style: ButtonStyle(
                                backgroundColor:
                                    const WidgetStatePropertyAll(
                                  gold,
                                ),

                                foregroundColor:
                                    const WidgetStatePropertyAll(
                                  Colors.black,
                                ),

                                shape:
                                    WidgetStatePropertyAll(
                                  RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(10),
                                  ),
                                ),

                                side:
                                    WidgetStateProperty.resolveWith<
                                        BorderSide>(
                                  (states) => BorderSide(
                                    color: states.contains(
                                      WidgetState.focused,
                                    )
                                        ? Colors.white
                                        : gold,

                                    width: states.contains(
                                      WidgetState.focused,
                                    )
                                        ? 3
                                        : 1,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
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
