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
