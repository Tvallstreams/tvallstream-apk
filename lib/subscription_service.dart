// subscription_service.dart - BUILD 243 ANDROID
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

enum SubscriptionStatus { active, expired, invalid, unlinked, unavailable }

class SubscriptionState {
  final SubscriptionStatus status;
  final String? expiry;
  final int? daysRemaining;

  const SubscriptionState(this.status, {this.expiry, this.daysRemaining});
}

class SubscriptionService {
  const SubscriptionService();

  Future<SubscriptionState> check({required String fixedMac}) async {
    const unavailable = SubscriptionState(SubscriptionStatus.unavailable);
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    final mac = fixedMac.trim().toLowerCase();
    if (uid == null || mac.isEmpty) return unavailable;

    try {
      debugPrint('[TVAllstream][Subscription] RPC_START');

      final result = await client
          .rpc('consultar_estado_subscricao')
          .timeout(const Duration(seconds: 15));

      debugPrint(
        '[TVAllstream][Subscription] RPC_RESPONSE ${result.runtimeType}',
      );

      if (result is List) {
        debugPrint('[TVAllstream][Subscription] ROWS ${result.length}');
      }
      if (client.auth.currentUser?.id != uid) return unavailable;
      if (result is! List) return unavailable;
      if (result.isEmpty) {
        return const SubscriptionState(SubscriptionStatus.unlinked);
      }
      if (result.length != 1 || result.first is! Map) return unavailable;
      final row = result.first as Map;
      if (row['mac_address']?.toString().trim().toLowerCase() != mac) {
        return const SubscriptionState(SubscriptionStatus.invalid);
      }
      final expiry = row['expire_date']?.toString();
      final days = row['dias_restantes'];
      final status = switch (row['estado']) {
        'active' => SubscriptionStatus.active,
        'expired' => SubscriptionStatus.expired,
        'invalid' => SubscriptionStatus.invalid,
        _ => SubscriptionStatus.unavailable,
      };
      if (status == SubscriptionStatus.active ||
          status == SubscriptionStatus.expired) {
        if (expiry == null ||
            DateTime.tryParse(expiry) == null ||
            days is! int ||
            (status == SubscriptionStatus.active && days < 0) ||
            (status == SubscriptionStatus.expired && days >= 0)) {
          return unavailable;
        }
      }
      debugPrint('[TVAllstream][Subscription] STATUS ${status.name}');

      return SubscriptionState(
        status,
        expiry: expiry,
        daysRemaining: days is int ? days : null,
      );
    } catch (error) {
      debugPrint('[TVAllstream][Subscription] ERROR ${error.runtimeType}');

      if (error is PostgrestException) {
        debugPrint('[TVAllstream][Subscription] RPC_CODE ${error.code}');
      }

      return unavailable;
    }
  }
}

// Separate provider result: a failed request is never proof of expiration.
enum ProviderStatus { active, expired, rejected, unavailable }

class ProviderSubscriptionState {
  final ProviderStatus status;
  final DateTime? expiresAt;
  final int? httpStatus;
  const ProviderSubscriptionState(
    this.status, {
    this.expiresAt,
    this.httpStatus,
  });
}

extension ProviderSubscriptionCheck on SubscriptionService {
  Future<ProviderSubscriptionState> checkProvider({
    required String fixedMac,
  }) async {
    const unavailable = ProviderSubscriptionState(ProviderStatus.unavailable);
    final supabase = Supabase.instance.client;
    final uid = supabase.auth.currentUser?.id;
    final mac = fixedMac.trim().toLowerCase();
    if (uid == null || mac.isEmpty) return unavailable;
    final client = http.Client();
    try {
      final row = await supabase
          .from('mac_users')
          .select('mac_address,dns_url,username,password')
          .eq('auth_user_id', uid)
          .maybeSingle()
          .timeout(const Duration(seconds: 15));
      if (supabase.auth.currentUser?.id != uid ||
          row == null ||
          row['mac_address']?.toString().trim().toLowerCase() != mac) {
        return unavailable;
      }
      final dns = (row['dns_url'] ?? '').toString().trim();
      final user = (row['username'] ?? '').toString();
      final pass = (row['password'] ?? '').toString();
      final base = Uri.tryParse(dns);
      if (base == null ||
          !['http', 'https'].contains(base.scheme) ||
          base.host.isEmpty ||
          base.userInfo.isNotEmpty ||
          base.hasQuery ||
          base.hasFragment ||
          user.isEmpty ||
          pass.isEmpty) {
        return unavailable;
      }
      final endpoint = base.replace(
        path: '${base.path.replaceFirst(RegExp(r'/+$'), '')}/player_api.php',
        queryParameters: {'username': user, 'password': pass},
      );
      final request = http.Request('GET', endpoint)
        ..followRedirects = false
        ..headers.addAll({
          'User-Agent': 'Mozilla/5.0',
          'Accept': 'application/json',
        });
      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 20));
      if (supabase.auth.currentUser?.id != uid) return unavailable;
      if (response.statusCode != 200) {
        return ProviderSubscriptionState(
          ProviderStatus.unavailable,
          httpStatus: response.statusCode,
        );
      }
      final body = await response.stream.bytesToString().timeout(
        const Duration(seconds: 20),
      );
      if (supabase.auth.currentUser?.id != uid) return unavailable;
      final decoded = jsonDecode(body);
      if (decoded is! Map || decoded['user_info'] is! Map) return unavailable;
      final info = decoded['user_info'] as Map;
      final status = info['status']?.toString().trim().toLowerCase();
      final auth = info['auth']?.toString();
      final seconds = int.tryParse(info['exp_date']?.toString() ?? '');
      final expiry = seconds != null && seconds > 0 && seconds <= 253402300799
          ? DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true)
          : null;
      if (status == 'expired') {
        return ProviderSubscriptionState(
          ProviderStatus.expired,
          expiresAt: expiry,
        );
      }
      if (auth == '0' || status == 'disabled' || status == 'banned') {
        return const ProviderSubscriptionState(ProviderStatus.rejected);
      }
      if (auth != '1' || status != 'active') return unavailable;
      if (expiry != null && !DateTime.now().toUtc().isBefore(expiry)) {
        return ProviderSubscriptionState(
          ProviderStatus.expired,
          expiresAt: expiry,
        );
      }
      return ProviderSubscriptionState(
        ProviderStatus.active,
        expiresAt: expiry,
      );
    } catch (_) {
      return unavailable;
    } finally {
      client.close();
    }
  }
}
