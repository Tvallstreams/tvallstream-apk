import 'package:supabase_flutter/supabase_flutter.dart';

import 'dns_service.dart';
import 'subscription_management_service.dart';
import 'additional_subscription_service.dart';
import 'subscription_secure_storage.dart';
import 'additional_provider_service.dart';
import 'subscription_service.dart';

enum SubscriptionRegistrationStatus { saved, rejected, unavailable }

class SubscriptionRegistrationService {
  const SubscriptionRegistrationService();

  final _dns = const DnsService();
  final _subscriptions = const AdditionalSubscriptionService();
  final _storage = const SubscriptionSecureStorage();

  Future<SubscriptionRegistrationStatus> save({
    int? subscriptionId,
    required String title,
    required String dnsUrl,
    required String username,
    required String password,
  }) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;

    if (uid == null) {
      return SubscriptionRegistrationStatus.unavailable;
    }

    if (title.trim().isEmpty ||
        dnsUrl.trim().isEmpty ||
        username.trim().isEmpty ||
        password.isEmpty) {
      return SubscriptionRegistrationStatus.rejected;
    }

    try {
      if (subscriptionId == 0) {
        final items = await const SubscriptionManagementService().list();

        if (client.auth.currentUser?.id != uid) {
          return SubscriptionRegistrationStatus.unavailable;
        }

        final matches = items.where((item) => item.isPrimary).toList();

        if (matches.length != 1) {
          return SubscriptionRegistrationStatus.rejected;
        }

        final item = matches.single;

        String normalizeUrl(String value) =>
            value.trim().replaceFirst(RegExp(r'/+$'), '');

        if (normalizeUrl(item.dnsUrl) != normalizeUrl(dnsUrl) ||
            item.username != username ||
            item.password != password ||
            item.title.trim() != title.trim()) {
          return SubscriptionRegistrationStatus.rejected;
        }

        return SubscriptionRegistrationStatus.saved;
      }

      final dnsStatus = await _dns.check(dnsUrl);

      if (dnsStatus == DnsStatus.unavailable) {
        return SubscriptionRegistrationStatus.unavailable;
      }

      if (dnsStatus != DnsStatus.authorized) {
        return SubscriptionRegistrationStatus.rejected;
      }

      final items = await _subscriptions.list();

      String normalize(String value) =>
          value.trim().replaceFirst(RegExp(r'/+$'), '');

      final matches = items
          .where(
            (item) =>
                normalize(item.dnsUrl) == normalize(dnsUrl) &&
                item.username == username,
          )
          .toList();

      if (matches.length != 1) {
        return SubscriptionRegistrationStatus.rejected;
      }

      final item = matches.single;

      if (subscriptionId != null && item.id != subscriptionId) {
        return SubscriptionRegistrationStatus.rejected;
      }

      if (client.auth.currentUser?.id != uid) {
        return SubscriptionRegistrationStatus.unavailable;
      }

      final result = await const AdditionalProviderService().check(
        subscriptionId: item.id,
        dnsUrl: item.dnsUrl,
        username: username,
        password: password,
      );

      if (client.auth.currentUser?.id != uid) {
        return SubscriptionRegistrationStatus.unavailable;
      }

      if (result.status == ProviderStatus.unavailable) {
        return SubscriptionRegistrationStatus.unavailable;
      }

      if (result.status != ProviderStatus.active) {
        return SubscriptionRegistrationStatus.rejected;
      }

      final revision = result.revision;

      if (revision == null ||
          revision.isEmpty ||
          client.auth.currentUser?.id != uid) {
        return SubscriptionRegistrationStatus.unavailable;
      }

      final authorization = await _subscriptions.checkRevision(
        id: item.id,
        revision: revision,
      );

      if (client.auth.currentUser?.id != uid ||
          authorization == AdditionalSubscriptionStatus.unavailable) {
        return SubscriptionRegistrationStatus.unavailable;
      }

      if (authorization != AdditionalSubscriptionStatus.authorized) {
        return SubscriptionRegistrationStatus.rejected;
      }

      await _storage.save(
        revision: revision,
        uid: uid,
        subscriptionId: item.id,
        title: title.trim(),
        dnsUrl: item.dnsUrl,
        username: username,
        password: password,
      );

      if (client.auth.currentUser?.id != uid) {
        return SubscriptionRegistrationStatus.unavailable;
      }

      final finalAuthorization = await _subscriptions.checkRevision(
        id: item.id,
        revision: revision,
      );

      if (client.auth.currentUser?.id != uid ||
          finalAuthorization == AdditionalSubscriptionStatus.unavailable) {
        return SubscriptionRegistrationStatus.unavailable;
      }

      if (finalAuthorization != AdditionalSubscriptionStatus.authorized) {
        return SubscriptionRegistrationStatus.rejected;
      }

      return SubscriptionRegistrationStatus.saved;
    } catch (_) {
      return SubscriptionRegistrationStatus.unavailable;
    }
  }
}
