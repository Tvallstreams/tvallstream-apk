// account_page.dart - BUILD 266 WINDOWS GOLD (visual only)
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

  static const gold = Color(0xFFF0C778);
  static const background = Color(0xFF080808);
  static const panel = Color(0xFF171717);
  static const lineGold = Color(0xFFB48B4A);
  static const focusGold = Color(0xFFFFDF88);
  static const focusText = Color(0xFFFFE0A0);
  static const focusedPanel = Color(0xFF24211B);
  static const mutedText = Color(0xFFBFB8AA);
  static bool _focused(Set<WidgetState> states) => states.contains(WidgetState.focused) || states.contains(WidgetState.hovered);
  static Color _buttonText(Set<WidgetState> states) =>
      states.contains(WidgetState.disabled) ? mutedText : _focused(states) ? focusText : gold;
  static final ButtonStyle tvButtonStyle = ButtonStyle(
    foregroundColor: WidgetStateProperty.resolveWith(_buttonText),
    iconColor: WidgetStateProperty.resolveWith(_buttonText),
    backgroundColor: WidgetStateProperty.resolveWith((states) => _focused(states) ? focusedPanel : panel),
    side: WidgetStateProperty.resolveWith((states) => BorderSide(
      color: states.contains(WidgetState.disabled) ? const Color(0xFF554A36) : _focused(states) ? focusGold : lineGold,
      width: _focused(states) ? 2.5 : 1,
    )),
    shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
    overlayColor: const WidgetStatePropertyAll(Color(0x12F0C778)),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
  );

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
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, color: lineGold),
          ),
          leading: TextButton.icon(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back),
            label: Text(t.home, overflow: TextOverflow.ellipsis),
            style: tvButtonStyle,
          ),
          title: const Text('TVAllstream', style: TextStyle(
            color: gold, fontWeight: FontWeight.bold,
          )),
        ),
        body: Focus(
          autofocus: true,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 830),
                child: Column(
                  children: [
                    Image.asset('assets/images/logo.png',
                      width: 82, height: 82, fit: BoxFit.contain),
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
                        border: Border.all(color: lineGold),
                      ),
                      child: Column(
                        children: [
                          Text(t.deviceMac, textAlign: TextAlign.center,
                            style: const TextStyle(color: mutedText, fontSize: 16)),
                          const SizedBox(height: 12),
                          SelectableText(fixedMac.isEmpty ? '—' : fixedMac.toUpperCase(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: gold, fontSize: 26,
                              fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: fixedMac.isEmpty ? null : () => _copy(context),
                            icon: const Icon(Icons.copy, size: 18),
                            label: Text(t.copyMac.toUpperCase()),
                            style: tvButtonStyle.copyWith(
                              padding: const WidgetStatePropertyAll(
                                EdgeInsets.symmetric(horizontal: 24, vertical: 12)),
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Divider(color: lineGold),
                          const SizedBox(height: 18),
                          Row(children: [
                            const Icon(Icons.calendar_month, color: gold, size: 22),
                            const SizedBox(width: 12),
                            Expanded(child: Text(t.expiry,
                              style: const TextStyle(color: mutedText, fontSize: 16))),
                            const SizedBox(width: 12),
                            Flexible(child: Text(formattedExpiry(context),
                              textAlign: TextAlign.right,
                              style: const TextStyle(color: gold, fontSize: 16,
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
                        style: tvButtonStyle.copyWith(
                          elevation: const WidgetStatePropertyAll(0),
                          padding: const WidgetStatePropertyAll(
                            EdgeInsets.symmetric(vertical: 18)),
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
