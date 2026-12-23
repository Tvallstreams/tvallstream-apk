import 'package:supabase_flutter/supabase_flutter.dart';
import 'device_identity.dart';

class ManagedSubscription {
  final int id;
  final String title;
  final String username;
  final String password;
  final String dnsUrl;
  final bool active;

  const ManagedSubscription({
    required this.id,
    required this.title,
    required this.username,
    required this.password,
    required this.dnsUrl,
    required this.active,
  });

  bool get isPrimary => id == 0;
}

class SubscriptionManagementService {
  const SubscriptionManagementService();

  Future<List<ManagedSubscription>> list() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    final mac = await DeviceIdentity.getFixedMac();

    if (uid == null ||
        mac == null ||
        mac.trim().isEmpty ||
        client.auth.currentUser?.id != uid) {
      throw StateError('Session unavailable');
    }

    final rows = await client
        .rpc('app_consultar_subscricoes_gestao', params: {'p_mac': mac})
        .timeout(const Duration(seconds: 15));

    if (rows is! List || client.auth.currentUser?.id != uid) {
      throw StateError('Subscriptions unavailable');
    }

    final items = <ManagedSubscription>[];

    for (final raw in rows) {
      final row = Map<String, dynamic>.from(raw as Map);
      final id = row['id'];
      final state = row['estado'];

      if (id is! int || id < 0 || !['active', 'inactive'].contains(state)) {
        throw StateError('Invalid subscription');
      }

      final password = await client
          .rpc(
            'app_consultar_password_gestao',
            params: {'p_mac': mac, 'p_subscricao_id': id},
          )
          .timeout(const Duration(seconds: 15));

      if (client.auth.currentUser?.id != uid || password is! String) {
        throw StateError('Credentials unavailable');
      }

      items.add(
        ManagedSubscription(
          id: id,
          title: row['title'] as String,
          username: row['username'] as String,
          password: password,
          dnsUrl: row['dns_url'] as String,
          active: state == 'active',
        ),
      );
    }

    return List.unmodifiable(items);
  }
}
