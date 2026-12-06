// account_page.dart - BUILD 229 ANDROID
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'l10n/app_localizations.dart';

class AccountPage extends StatelessWidget {
  final String fixedMac;
  final String deviceId;
  final String mac;
  final String expireDate;

  const AccountPage({super.key, required this.fixedMac,
    required this.deviceId, required this.mac, required this.expireDate});

  static const gold = Color(0xFFFFD700);
  static const background = Color(0xFF0A0A0A);
  static const panel = Color(0xFF1A1A1A);

  String formattedExpiry(BuildContext context) {
    final date = DateTime.tryParse(expireDate);
    if (date == null) return expireDate;
    return DateFormat.yMd(Localizations.localeOf(context).toString()).format(date);
  }

  Future<void> _copy(BuildContext context) async {
    if (fixedMac.isEmpty) return;
    try {
      await Clipboard.setData(ClipboardData(text: fixedMac));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppLocalizations.of(context).copySuccess),
        backgroundColor: const Color(0xFF333333),
        duration: const Duration(seconds: 2),
      ));
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppLocalizations.of(context).error),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final expiry = DateTime.tryParse(expireDate);
    final now = DateTime.now();
    final active = expiry != null && !DateTime(expiry.year, expiry.month, expiry.day)
        .isBefore(DateTime(now.year, now.month, now.day));
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape):
            () => Navigator.maybePop(context),
      },
      child: Scaffold(
        backgroundColor: background,
        body: SafeArea(
          child: LayoutBuilder(builder: (context, constraints) {
            final compact = constraints.maxHeight < 520;
            final gap = compact ? 6.0 : 18.0;
            final logoSize = compact ? 64.0 : 110.0;
            return Column(children: [
              Row(children: [
                TextButton.icon(
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back),
                  label: Text(t.home),
                  style: TextButton.styleFrom(foregroundColor: gold),
                ),
                const SizedBox(width: 12),
                const Expanded(child: Text('TvAllStream',
                  style: TextStyle(color: gold, fontWeight: FontWeight.bold))),
              ]),
              Expanded(child: Center(child: SingleChildScrollView(
                padding: EdgeInsets.all(compact ? 8 : 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 650),
                  child: FocusTraversalGroup(child: Column(children: [
                    Image.asset('assets/images/logo.png', width: logoSize,
                      height: logoSize, fit: BoxFit.contain),
                    SizedBox(height: gap),
                    Text(t.myAccount.toUpperCase(), textAlign: TextAlign.center,
                      style: TextStyle(color: gold, fontSize: compact ? 20 : 28,
                        fontWeight: FontWeight.bold)),
                    Text(active ? t.activated : t.activationPending,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: active ? Colors.greenAccent : gold,
                        fontWeight: FontWeight.bold)),
                    SizedBox(height: gap),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(compact ? 10 : 24),
                      decoration: BoxDecoration(color: panel,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFF665522))),
                      child: Column(children: [
                        Text(t.deviceMac, textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.grey, fontSize: 12)),
                        SizedBox(height: gap),
                        SelectableText(fixedMac.isEmpty ? '—' : fixedMac.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: gold, fontSize: compact ? 18 : 21,
                            fontWeight: FontWeight.bold)),
                        SizedBox(height: gap),
                        OutlinedButton.icon(
                          autofocus: fixedMac.isNotEmpty,
                          onPressed: fixedMac.isEmpty ? null : () => _copy(context),
                          icon: const Icon(Icons.copy, size: 18),
                          label: Text(t.copyMac.toUpperCase()),
                          style: ButtonStyle(
                            foregroundColor: const WidgetStatePropertyAll(gold),
                            backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) =>
                              states.contains(WidgetState.focused) ? const Color(0xFF55461D) : null),
                            side: WidgetStateProperty.resolveWith<BorderSide>((states) =>
                              BorderSide(color: states.contains(WidgetState.focused) ? Colors.white : gold,
                                width: states.contains(WidgetState.focused) ? 2 : 1)),
                          ),
                        ),
                        const Divider(color: Colors.white24),
                        Row(children: [
                          const Icon(Icons.calendar_month, color: gold, size: 22),
                          const SizedBox(width: 8),
                          Expanded(child: Text(t.expiry, style: const TextStyle(color: Colors.white70))),
                          const SizedBox(width: 8),
                          Flexible(child: Text(formattedExpiry(context), textAlign: TextAlign.right,
                            style: const TextStyle(color: gold, fontWeight: FontWeight.bold))),
                        ]),
                      ]),
                    ),
                    SizedBox(height: gap),
                    SizedBox(width: double.infinity, child: ElevatedButton.icon(
                      onPressed: () => Navigator.maybePop(context),
                      icon: const Icon(Icons.home),
                      label: Text(t.home.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold)),
                      style: ButtonStyle(
                        backgroundColor: const WidgetStatePropertyAll(gold),
                        foregroundColor: const WidgetStatePropertyAll(Colors.black),
                        side: WidgetStateProperty.resolveWith<BorderSide>((states) =>
                          BorderSide(color: states.contains(WidgetState.focused) ? Colors.white : gold,
                            width: states.contains(WidgetState.focused) ? 3 : 1)),
                      ),
                    )),
                  ])),
                ),
              ))),
            ]);
          }),
        ),
      ),
    );
  }
}
