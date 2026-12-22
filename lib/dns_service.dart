import 'package:supabase_flutter/supabase_flutter.dart';

enum DnsStatus { authorized, rejected, unavailable }

class AuthorizedDns {
  final int id;
  final String title;
  final String url;

  const AuthorizedDns({
    required this.id,
    required this.title,
    required this.url,
  });
}

class DnsService {
  const DnsService();

  Future<List<AuthorizedDns>> list() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;

    if (uid == null) {
      throw StateError('Session unavailable');
    }

    final rows = await client.rpc('app_listar_dns')
        .timeout(const Duration(seconds: 15));

    if (client.auth.currentUser?.id != uid || rows is! List) {
      throw StateError('DNS list unavailable');
    }

    return List<AuthorizedDns>.unmodifiable(
      rows.map((row) {
        final data = row as Map;
        return AuthorizedDns(
          id: data['id'] as int,
          title: data['title'] as String,
          url: data['dns_url'] as String,
        );
      }),
    );
  }

  Future<DnsStatus> check(String url) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;

    if (uid == null) return DnsStatus.unavailable;

    try {
      final result = await client.rpc(
        'app_dns_autorizado',
        params: {'p_dns_url': url.trim()},
      ).timeout(const Duration(seconds: 15));

      if (client.auth.currentUser?.id != uid) {
        return DnsStatus.unavailable;
      }

      if (result == true) return DnsStatus.authorized;
      if (result == false) return DnsStatus.rejected;

      return DnsStatus.unavailable;
    } catch (_) {
      return DnsStatus.unavailable;
    }
  }
}