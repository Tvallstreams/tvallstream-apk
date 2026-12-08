// account_page.dart - BUILD 243 ANDROID
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'l10n/app_localizations.dart';
import 'subscription_service.dart';

class AccountPage extends StatefulWidget {
  final String fixedMac, deviceId, mac, expireDate;
  const AccountPage({super.key, required this.fixedMac,
    required this.deviceId, required this.mac, required this.expireDate});
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  static const gold = Color(0xFFFFD700);
  SubscriptionState? _state;
  Timer? _timer;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _refresh());
  }

  Future<void> _refresh() async {
    if (_checking || !mounted) return;
    _checking = true;
    try {
      final client = Supabase.instance.client;
      final result = client.auth.currentUser?.id == widget.deviceId
          ? await const SubscriptionService().check(fixedMac: widget.fixedMac)
          : const SubscriptionState(SubscriptionStatus.invalid);
      if (!mounted) return;
      setState(() => _state = client.auth.currentUser?.id == widget.deviceId
          ? result : const SubscriptionState(SubscriptionStatus.invalid));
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
      case 'pt': return ['Validade administrativa confirmada', 'Subscrição expirada', 'Estado por confirmar'];
      case 'es': return ['Validez administrativa confirmada', 'Suscripción vencida', 'Estado por confirmar'];
      case 'fr': return ['Validité administrative confirmée', 'Abonnement expiré', 'État à confirmer'];
      case 'de': return ['Verwaltungsgültigkeit bestätigt', 'Abonnement abgelaufen', 'Status unbestätigt'];
      case 'it': return ['Validità amministrativa confermata', 'Abbonamento scaduto', 'Stato da confermare'];
      case 'nl': return ['Administratieve geldigheid bevestigd', 'Abonnement verlopen', 'Status onbevestigd'];
      default: return ['Administrative validity confirmed', 'Subscription expired', 'Status unconfirmed'];
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final status = _state?.status;
    final linked = status == SubscriptionStatus.active || status == SubscriptionStatus.expired;
    final labels = _labels(Localizations.localeOf(context));
    final date = DateTime.tryParse(_state?.expiry ?? '');
    final expiry = date == null ? '—' : DateFormat.yMd(Localizations.localeOf(context).toString()).format(date);
    final association = linked ? t.activated : status == SubscriptionStatus.unlinked
        ? t.activationPending : status == SubscriptionStatus.invalid ? t.error
        : status == null ? t.loading : t.connectionError;
    final subscription = status == SubscriptionStatus.active ? labels[0]
        : status == SubscriptionStatus.expired ? labels[1] : labels[2];
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.maybePop(context),
        const SingleActivator(LogicalKeyboardKey.goBack): () => Navigator.maybePop(context),
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        body: SafeArea(child: LayoutBuilder(builder: (context, constraints) {
          final compact = constraints.maxHeight < 520;
          final gap = compact ? 6.0 : 18.0;
          final logoSize = compact ? 64.0 : 110.0;
          return Column(children: [
            Row(children: [
              TextButton.icon(onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back), label: Text(t.home),
                style: TextButton.styleFrom(foregroundColor: gold)),
              const SizedBox(width: 12),
              const Expanded(child: Text('TvAllStream', style: TextStyle(color: gold, fontWeight: FontWeight.bold))),
            ]),
            Expanded(child: Center(child: SingleChildScrollView(
              padding: EdgeInsets.all(compact ? 8 : 24),
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 650),
                child: FocusTraversalGroup(child: Column(children: [
                  Image.asset('assets/images/logo.png', width: logoSize, height: logoSize, fit: BoxFit.contain),
                  SizedBox(height: gap),
                  Text(t.myAccount.toUpperCase(), textAlign: TextAlign.center,
                    style: TextStyle(color: gold, fontSize: compact ? 20 : 28, fontWeight: FontWeight.bold)),
                  Text(association, textAlign: TextAlign.center,
                    style: TextStyle(color: linked ? Colors.greenAccent : gold, fontWeight: FontWeight.bold)),
                  SizedBox(height: gap),
                  Container(width: double.infinity, padding: EdgeInsets.all(compact ? 10 : 24),
                    decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFF665522))),
                    child: Column(children: [
                      Text(t.deviceMac, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                      SizedBox(height: gap),
                      Text(widget.fixedMac.isEmpty ? '—' : widget.fixedMac.toUpperCase(), textAlign: TextAlign.center,
                        style: TextStyle(color: gold, fontSize: compact ? 18 : 21, fontWeight: FontWeight.bold)),
                      SizedBox(height: gap),
                      const Divider(color: Colors.white24),
                      Row(children: [
                        const Icon(Icons.calendar_month, color: gold, size: 22),
                        const SizedBox(width: 8),
                        Expanded(child: Text(t.expiry, style: const TextStyle(color: Colors.white70))),
                        Flexible(child: Text(expiry, textAlign: TextAlign.right,
                          style: const TextStyle(color: gold, fontWeight: FontWeight.bold))),
                      ]),
                      SizedBox(height: gap),
                      Text(subscription, textAlign: TextAlign.center, style: TextStyle(
                        color: status == SubscriptionStatus.expired ? Colors.redAccent : gold,
                        fontWeight: FontWeight.bold)),
                    ])),
                  SizedBox(height: gap),
                  SizedBox(width: double.infinity, child: ElevatedButton.icon(
                    autofocus: true, onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.home), label: Text(t.home.toUpperCase()),
                    style: ButtonStyle(backgroundColor: const WidgetStatePropertyAll(gold),
                      foregroundColor: const WidgetStatePropertyAll(Colors.black),
                      side: WidgetStateProperty.resolveWith<BorderSide>((states) => BorderSide(
                        color: states.contains(WidgetState.focused) ? Colors.white : gold,
                        width: states.contains(WidgetState.focused) ? 3 : 1))),
                  )),
                ]))),
            ))),
          ]);
        })),
      ),
    );
  }
}
