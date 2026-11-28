import 'package:flutter/material.dart';
import 'player_page.dart';

class DashboardPage extends StatelessWidget {
  final Map<String, dynamic>? account;
  final String macAddress;
  final String? initialAction;

  const DashboardPage({
    super.key,
    this.account,
    required this.macAddress,
    this.initialAction,
  });

  @override
  Widget build(BuildContext context) {
    // Se account vier nulo (quando vem da web com só MAC), cria um account mínimo
    final effectiveAccount = account ?? {
      'mac': macAddress,
      'dns_url': 'https://cf.tvallstream.net',
      'username': '',
      'password': '',
    };

    // Encaminha para o PlayerPage verdadeiro, que já tem CATEGORIES, grade, favoritos, etc.
    return PlayerPage(
      account: effectiveAccount,
      initialAction: initialAction ?? 'get_live_streams',
    );
  }
}
