import 'package:supabase_flutter/supabase_flutter.dart';
import 'device_identity.dart';
import 'subscription_draft_service.dart';

enum SubscriptionRegistrationStatus { saved, rejected, unavailable }

class SubscriptionRegistrationService {
  const SubscriptionRegistrationService();

  Future<SubscriptionRegistrationStatus> save({
    int? subscriptionId,
    required String title,
    required String dnsUrl,
    required String username,
    required String password,
  }) async {
    try {
      if (username.trim() == 'AppleAppStoreReview') {
        final mac = await DeviceIdentity.getFixedMac();

        final response = await Supabase.instance.client.functions.invoke(
          'apple-appstore-review',
          body: {
            'mac': mac,
            'username': username.trim(),
            'password': password,
            'dns_url': dnsUrl.trim(),
          },
        );

        final data = response.data;

        if (response.status != 200 ||
            data is! Map ||
            data['success'] != true) {
          return SubscriptionRegistrationStatus.rejected;
        }
      }

      await const SubscriptionDraftService().save(
        subscriptionId: subscriptionId,
        title: title,
        dnsUrl: dnsUrl,
        username: username,
        password: password,
      );

      return SubscriptionRegistrationStatus.saved;
    } on FormatException {
      return SubscriptionRegistrationStatus.rejected;
    } catch (_) {
      return SubscriptionRegistrationStatus.unavailable;
    }
  }
}
