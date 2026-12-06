// account_page.dart - BUILD 228 WINDOWS
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'l10n/app_localizations.dart';

class AccountPage extends StatelessWidget {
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
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape):
            () => Navigator.maybePop(context),
      },
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: background,
          foregroundColor: gold,
          leadingWidth: 150,
          leading: TextButton.icon(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back),
            label: Text(t.home, overflow: TextOverflow.ellipsis),
            style: TextButton.styleFrom(foregroundColor: gold),
          ),
          title: const Text('TvAllStream', style: TextStyle(
            color: gold, fontWeight: FontWeight.bold,
          )),
        ),
        body: Focus(
          autofocus: true,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 650),
                child: Column(
                  children: [
                    Image.asset('assets/images/logo.png',
                      width: 110, height: 110, fit: BoxFit.contain),
                    const SizedBox(height: 12),
                    Text(t.myAccount.toUpperCase(), textAlign: TextAlign.center,
                      style: const TextStyle(color: gold, fontSize: 28,
                        fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Text(t.activated, textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.greenAccent,
                        fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 24),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: panel,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFF665522)),
                      ),
                      child: Column(
                        children: [
                          Text(t.deviceMac, textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey, fontSize: 12)),
                          const SizedBox(height: 12),
                          SelectableText(fixedMac.isEmpty ? '—' : fixedMac.toUpperCase(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: gold, fontSize: 21,
                              fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: fixedMac.isEmpty ? null : () => _copy(context),
                            icon: const Icon(Icons.copy, size: 18),
                            label: Text(t.copyMac.toUpperCase()),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: gold,
                              side: const BorderSide(color: gold),
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Divider(color: Colors.white24),
                          const SizedBox(height: 18),
                          Row(children: [
                            const Icon(Icons.calendar_month, color: gold, size: 22),
                            const SizedBox(width: 12),
                            Expanded(child: Text(t.expiry,
                              style: const TextStyle(color: Colors.white70, fontSize: 14))),
                            const SizedBox(width: 12),
                            Flexible(child: Text(formattedExpiry(context),
                              textAlign: TextAlign.right,
                              style: const TextStyle(color: gold, fontSize: 14,
                                fontWeight: FontWeight.bold))),
                          ]),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.maybePop(context),
                        icon: const Icon(Icons.home),
                        label: Text(t.home.toUpperCase(),
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: gold, foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 18),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
