// account_page.dart - BUILD 228 WINDOWS
// Pagina de informacoes do aparelho e da licenca.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

  String get formattedExpiry {
    final date = DateTime.tryParse(expireDate);

    if (date == null) return expireDate;

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  Future<void> _copy(
    BuildContext context,
    String value,
    String label,
  ) async {
    if (value.isEmpty) return;

    try {
      await Clipboard.setData(
        ClipboardData(text: value),
      );

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$label copiado com sucesso!'),
          backgroundColor: const Color(0xFF333333),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível copiar.'),
        ),
      );
    }
  }

  Widget _identifier(
    BuildContext context, {
    required String title,
    required String value,
    required String buttonLabel,
    bool uppercase = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.grey,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 12),
        SelectableText(
          value.isEmpty
              ? 'Indisponível'
              : uppercase
                  ? value.toUpperCase()
                  : value,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: gold,
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: OutlinedButton.icon(
            onPressed: value.isEmpty
                ? null
                : () => _copy(
                      context,
                      value,
                      buttonLabel,
                    ),
            icon: const Icon(Icons.copy, size: 18),
            label: Text('COPIAR $buttonLabel'),
            style: OutlinedButton.styleFrom(
              foregroundColor: gold,
              side: const BorderSide(color: gold),
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 12,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _infoRow(
    IconData icon,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: gold, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 14,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: gold,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(
          LogicalKeyboardKey.escape,
        ): () => Navigator.maybePop(context),
      },
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: background,
          foregroundColor: gold,
          leadingWidth: 110,
          leading: TextButton.icon(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back),
            label: const Text('HOME'),
            style: TextButton.styleFrom(
              foregroundColor: gold,
            ),
          ),
          title: const Text(
            'TvAllStream',
            style: TextStyle(
              color: gold,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: Focus(
          autofocus: true,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 650,
                ),
                child: Column(
                  children: [
                    Image.asset(
                      'assets/images/logo.png',
                      width: 110,
                      height: 110,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'A MINHA CONTA',
                      style: TextStyle(
                        color: gold,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'APARELHO ATIVADO',
                      style: TextStyle(
                        color: Colors.greenAccent,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: panel,
                        borderRadius:
                            BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFF665522),
                        ),
                      ),
                      child: Column(
                        children: [
                          _identifier(
                            context,
                            title: 'MAC DO APARELHO',
                            value: fixedMac,
                            buttonLabel: 'MAC',
                            uppercase: true,
                          ),
                          const SizedBox(height: 18),
                          const Divider(
                            color: Colors.white24,
                          ),
                          const SizedBox(height: 18),
                          _infoRow(
                            Icons.calendar_month,
                            'Validade da subscrição',
                            formattedExpiry,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            Navigator.maybePop(context),
                        icon: const Icon(Icons.home),
                        label: const Text(
                          'VOLTAR À PÁGINA PRINCIPAL',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: gold,
                          foregroundColor: Colors.black,
                          padding:
                              const EdgeInsets.symmetric(
                            vertical: 18,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Pressiona ESC para voltar.',
                      style: TextStyle(color: Colors.grey),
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
