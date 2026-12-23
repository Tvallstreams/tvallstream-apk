import 'package:supabase_flutter/supabase_flutter.dart';

class SubscriptionOwnerService {
  const SubscriptionOwnerService();

  Future<Map<String, dynamic>?> find({
    required String uid,
    required String mac,
  }) async {
    final client = Supabase.instance.client;

    if (uid.isEmpty ||
        mac.trim().isEmpty ||
        client.auth.currentUser?.id != uid) {
      throw StateError('Session unavailable');
    }

    final rows = await client
        .rpc('app_consultar_identidade_subscricao', params: {'p_mac': mac})
        .timeout(const Duration(seconds: 15));

    if (client.auth.currentUser?.id != uid || rows is! List) {
      throw StateError('Identity unavailable');
    }

    if (rows.isEmpty) return null;

    if (rows.length != 1) {
      throw StateError('Invalid identity');
    }

    final row = Map<String, dynamic>.from(rows.single as Map);

    if (row['mac_address'].toString().trim().toLowerCase() !=
        mac.trim().toLowerCase()) {
      throw StateError('Identity mismatch');
    }

    return row;
  }
}
