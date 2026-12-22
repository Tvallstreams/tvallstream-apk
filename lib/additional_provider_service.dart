import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'subscription_service.dart';
import 'additional_subscription_service.dart';

class AdditionalProviderResult
    extends ProviderSubscriptionState {
  final String? revision;

  const AdditionalProviderResult(
    super.status, {
    super.expiresAt,
    super.httpStatus,
    this.revision,
  });
}

class AdditionalProviderService {
  const AdditionalProviderService();

  Future<AdditionalProviderResult> check({
    required int subscriptionId,
    required String dnsUrl,
    required String username,
    required String password,
  }) async {
    const unavailable =
        AdditionalProviderResult(ProviderStatus.unavailable);

    final supabase = Supabase.instance.client;
    final uid = supabase.auth.currentUser?.id;

    if (uid == null) return unavailable;

    final base = Uri.tryParse(dnsUrl.trim());

    if (base == null ||
        !['http', 'https'].contains(base.scheme) ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        username.isEmpty ||
        password.isEmpty) {
      return unavailable;
    }

    final client = http.Client();

    try {
      final revision =
          await const AdditionalSubscriptionService()
              .validateWithRevision(
        id: subscriptionId,
        dnsUrl: dnsUrl,
        username: username,
        password: password,
      );

      if (supabase.auth.currentUser?.id != uid) {
        return unavailable;
      }

      if (revision == null) {
        return const AdditionalProviderResult(
          ProviderStatus.rejected,
        );
      }

      final endpoint = base.replace(
        path:
            '${base.path.replaceFirst(RegExp(r'/+$'), '')}/player_api.php',
        queryParameters: {
          'username': username,
          'password': password,
        },
      );

      final request = http.Request('GET', endpoint)
        ..followRedirects = false
        ..headers.addAll({
          'User-Agent': 'Mozilla/5.0',
          'Accept': 'application/json',
        });

      final response = await client.send(request)
          .timeout(const Duration(seconds: 20));

      if (supabase.auth.currentUser?.id != uid) {
        return unavailable;
      }

      if (response.statusCode != 200) {
        return AdditionalProviderResult(
          ProviderStatus.unavailable,
          httpStatus: response.statusCode,
        );
      }

      final body = await response.stream.bytesToString()
          .timeout(const Duration(seconds: 20));

      if (supabase.auth.currentUser?.id != uid) {
        return unavailable;
      }

      final decoded = jsonDecode(body);

      if (decoded is! Map ||
          decoded['user_info'] is! Map) {
        return unavailable;
      }

      final info = decoded['user_info'] as Map;

      final status =
          info['status']?.toString().trim().toLowerCase();

      final auth = info['auth']?.toString();

      final seconds = int.tryParse(
        info['exp_date']?.toString() ?? '',
      );

      final expiry = seconds != null &&
              seconds > 0 &&
              seconds <= 253402300799
          ? DateTime.fromMillisecondsSinceEpoch(
              seconds * 1000,
              isUtc: true,
            )
          : null;

      if (status == 'expired') {
        return AdditionalProviderResult(
          ProviderStatus.expired,
          expiresAt: expiry,
        );
      }

      if (auth == '0' ||
          status == 'disabled' ||
          status == 'banned') {
        return const AdditionalProviderResult(
          ProviderStatus.rejected,
        );
      }

      if (auth != '1' || status != 'active') {
        return unavailable;
      }

      if (expiry != null &&
          !DateTime.now().toUtc().isBefore(expiry)) {
        return AdditionalProviderResult(
          ProviderStatus.expired,
          expiresAt: expiry,
        );
      }

      final revisionStatus =
          await const AdditionalSubscriptionService()
              .checkRevision(
        id: subscriptionId,
        revision: revision,
      );

      if (supabase.auth.currentUser?.id != uid ||
          revisionStatus ==
              AdditionalSubscriptionStatus.unavailable) {
        return unavailable;
      }

      if (revisionStatus !=
          AdditionalSubscriptionStatus.authorized) {
        return const AdditionalProviderResult(
          ProviderStatus.rejected,
        );
      }

      return AdditionalProviderResult(
        ProviderStatus.active,
        expiresAt: expiry,
        revision: revision,
      );
    } catch (_) {
      return unavailable;
    } finally {
      client.close();
    }
  }
}