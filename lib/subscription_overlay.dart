// subscription_overlay.dart - BUILD 243 ANDROID
import 'package:flutter/material.dart';

/// Presentation only. The subscription coordinator controls visibility,
/// daily deduplication and the ten-second display duration.
class SubscriptionOverlay extends StatelessWidget {
  final Widget child;
  final int? warningDays;

  const SubscriptionOverlay({super.key, required this.child, this.warningDays});

  static const gold = Color(0xFFFFD700);

  List<String> _messages(Locale locale, int days) {
    switch (locale.languageCode) {
      case 'pt':
        return ['AVISO DE SUBSCRIÇÃO', days == 0 ? 'A sua subscrição expira hoje.' : days == 1 ? 'A sua subscrição expira amanhã.' : 'A sua subscrição expira dentro de $days dias.', 'Contacte o administrador para renovar.'];
      case 'es':
        return ['AVISO DE SUSCRIPCIÓN', days == 0 ? 'Su suscripción vence hoy.' : days == 1 ? 'Su suscripción vence mañana.' : 'Su suscripción vence en $days días.', 'Contacte con el administrador para renovar.'];
      case 'fr':
        return ['AVIS D’ABONNEMENT', days == 0 ? 'Votre abonnement expire aujourd’hui.' : days == 1 ? 'Votre abonnement expire demain.' : 'Votre abonnement expire dans $days jours.', 'Contactez votre administrateur pour renouveler.'];
      case 'de':
        return ['ABONNEMENTHINWEIS', days == 0 ? 'Ihr Abonnement läuft heute ab.' : days == 1 ? 'Ihr Abonnement läuft morgen ab.' : 'Ihr Abonnement läuft in $days Tagen ab.', 'Wenden Sie sich zur Verlängerung an den Administrator.'];
      case 'it':
        return ['AVVISO ABBONAMENTO', days == 0 ? 'Il suo abbonamento scade oggi.' : days == 1 ? 'Il suo abbonamento scade domani.' : 'Il suo abbonamento scade tra $days giorni.', 'Contatti l’amministratore per il rinnovo.'];
      case 'nl':
        return ['ABONNEMENTSMELDING', days == 0 ? 'Uw abonnement verloopt vandaag.' : days == 1 ? 'Uw abonnement verloopt morgen.' : 'Uw abonnement verloopt over $days dagen.', 'Neem contact op met de beheerder om te verlengen.'];
      default:
        return ['SUBSCRIPTION NOTICE', days == 0 ? 'Your subscription expires today.' : days == 1 ? 'Your subscription expires tomorrow.' : 'Your subscription expires in $days days.', 'Contact your administrator to renew.'];
    }
  }

  @override
  Widget build(BuildContext context) {
    final days = warningDays;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (days != null && days >= 0 && days <= 3)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeFocus(
                child: SafeArea(
                  minimum: const EdgeInsets.all(16),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 380),
                      child: _notice(context, days),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _notice(BuildContext context, int days) {
    final messages = _messages(Localizations.localeOf(context), days);
    return Material(
      color: const Color(0xF5111111),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: gold),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.warning_amber_rounded, color: gold),
              const SizedBox(width: 8),
              Expanded(child: Text(messages[0], style: const TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 15))),
            ]),
            const SizedBox(height: 10),
            Text(messages[1], style: const TextStyle(color: Colors.white, fontSize: 16)),
            const SizedBox(height: 6),
            Text(messages[2], style: const TextStyle(color: gold, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}
