import 'package:supabase_flutter/supabase_flutter.dart';

enum AdditionalSubscriptionStatus {
  authorized,
  rejected,
  unavailable,
}

class AdditionalSubscription {
  final int id;
  final String title;
  final int dnsId;
  final String dnsUrl;
  final String username;
  final String? expireDate;

  const AdditionalSubscription({
    required this.id,
    required this.title,
    required this.dnsId,
    required this.dnsUrl,
    required this.username,
    required this.expireDate,
  });

  factory AdditionalSubscription.fromJson(
    Map<String, dynamic> row,
  ) {
    return AdditionalSubscription(
      id: row['id'] as int,
      title: row['title'] as String,
      dnsId: row['dns_id'] as int,
      dnsUrl: row['dns_url'] as String,
      username: row['username'] as String,
      expireDate: row['expire_date']?.toString(),
    );
  }
}

class AdditionalSubscriptionService {
  const AdditionalSubscriptionService();

  Future<List<AdditionalSubscription>> list() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;

    if (uid == null) {
      throw StateError('Session unavailable');
    }

    final rows = await client
        .rpc('app_listar_subscricoes')
        .timeout(const Duration(seconds: 15));

    if (client.auth.currentUser?.id != uid ||
        rows is! List) {
      throw StateError('Subscriptions unavailable');
    }

    return List<AdditionalSubscription>.unmodifiable(
      rows.map((row) => AdditionalSubscription.fromJson(
        Map<String, dynamic>.from(row as Map),
      )),
    );
  }

  Future<AdditionalSubscriptionStatus> validate({
    required int id,
    required String dnsUrl,
    required String username,
    required String password,
  }) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;

    if (uid == null) {
      return AdditionalSubscriptionStatus.unavailable;
    }

    try {
      final result = await client.rpc(
        'app_validar_subscricao',
        params: {
          'p_subscricao_id': id,
          'p_dns_url': dnsUrl.trim(),
          'p_username': username,
          'p_password': password,
        },
      ).timeout(const Duration(seconds: 20));

      if (client.auth.currentUser?.id != uid) {
        return AdditionalSubscriptionStatus.unavailable;
      }

      if (result == true) {
        return AdditionalSubscriptionStatus.authorized;
      }

      if (result == false) {
        return AdditionalSubscriptionStatus.rejected;
      }

      return AdditionalSubscriptionStatus.unavailable;
    } catch (_) {
      return AdditionalSubscriptionStatus.unavailable;
    }
  }

  Future<String?> validateWithRevision({
    required int id,
    required String dnsUrl,
    required String username,
    required String password,
  }) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;

    if (uid == null) {
      throw StateError('Session unavailable');
    }

    final result = await client.rpc(
      'app_validar_subscricao_com_revisao',
      params: {
        'p_subscricao_id': id,
        'p_dns_url': dnsUrl.trim(),
        'p_username': username,
        'p_password': password,
      },
    ).timeout(const Duration(seconds: 20));

    if (client.auth.currentUser?.id != uid) {
      throw StateError('Session changed');
    }

    if (result == null) return null;

    if (result is! String || result.isEmpty) {
      throw StateError('Invalid revision');
    }

    return result;
  }

  Future<AdditionalSubscriptionStatus> checkRevision({
    required int id,
    required String revision,
  }) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;

    if (uid == null) {
      return AdditionalSubscriptionStatus.unavailable;
    }

    try {
      final result = await client.rpc(
        'app_verificar_revisao_subscricao',
        params: {
          'p_subscricao_id': id,
          'p_revisao': revision,
        },
      ).timeout(const Duration(seconds: 15));

      if (client.auth.currentUser?.id != uid) {
        return AdditionalSubscriptionStatus.unavailable;
      }

      if (result == true) {
        return AdditionalSubscriptionStatus.authorized;
      }

      if (result == false) {
        return AdditionalSubscriptionStatus.rejected;
      }

      return AdditionalSubscriptionStatus.unavailable;
    } catch (_) {
      return AdditionalSubscriptionStatus.unavailable;
    }
  }
}