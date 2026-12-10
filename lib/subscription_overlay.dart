
 // subscription_overlay.dart - BUILD 244 ANDROID

import 'package:flutter/material.dart';

/// Presentation only. The subscription coordinator controls visibility,
/// daily deduplication and the ten-second display duration.
class SubscriptionOverlay extends StatelessWidget {
  final Widget child;
  final int? warningDays;
  final bool expired;
  final bool renewed;
  final String? fixedMac;

  const SubscriptionOverlay({
    super.key,
    required this.child,
    this.warningDays,
    this.expired = false,
    this.renewed = false,
    this.fixedMac,
  });

  static const gold = Color(0xFFFFD700);

  List<String> _messages(Locale locale, int days) {
    switch (locale.languageCode) {
      case 'pt':
        return [
          'AVISO DE SUBSCRIÇÃO',
          days == 0
              ? 'A sua subscrição expira hoje.'
              : days == 1
                  ? 'A sua subscrição expira amanhã.'
                  : 'A sua subscrição expira dentro de $days dias.',
          'Contacte o administrador para renovar.',
        ];

      case 'es':
        return [
          'AVISO DE SUSCRIPCIÓN',
          days == 0
              ? 'Su suscripción vence hoy.'
              : days == 1
                  ? 'Su suscripción vence mañana.'
                  : 'Su suscripción vence en $days días.',
          'Contacte con el administrador para renovar.',
        ];

      case 'fr':
        return [
          'AVIS D’ABONNEMENT',
          days == 0
              ? 'Votre abonnement expire aujourd’hui.'
              : days == 1
                  ? 'Votre abonnement expire demain.'
                  : 'Votre abonnement expire dans $days jours.',
          'Contactez votre administrateur pour renouveler.',
        ];

      case 'de':
        return [
          'ABONNEMENTHINWEIS',
          days == 0
              ? 'Ihr Abonnement läuft heute ab.'
              : days == 1
                  ? 'Ihr Abonnement läuft morgen ab.'
                  : 'Ihr Abonnement läuft in $days Tagen ab.',
          'Wenden Sie sich zur Verlängerung an den Administrator.',
        ];

      case 'it':
        return [
          'AVVISO ABBONAMENTO',
          days == 0
              ? 'Il suo abbonamento scade oggi.'
              : days == 1
                  ? 'Il suo abbonamento scade domani.'
                  : 'Il suo abbonamento scade tra $days giorni.',
          'Contatti l’amministratore per il rinnovo.',
        ];

      case 'nl':
        return [
          'ABONNEMENTSMELDING',
          days == 0
              ? 'Uw abonnement verloopt vandaag.'
              : days == 1
                  ? 'Uw abonnement verloopt morgen.'
                  : 'Uw abonnement verloopt over $days dagen.',
          'Neem contact op met de beheerder om te verlengen.',
        ];

      default:
        return [
          'SUBSCRIPTION NOTICE',
          days == 0
              ? 'Your subscription expires today.'
              : days == 1
                  ? 'Your subscription expires tomorrow.'
                  : 'Your subscription expires in $days days.',
          'Contact your administrator to renew.',
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    if (expired) {
      return _expiredScreen(context);
    }

    final days = warningDays;

    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (renewed ||
            (days != null && days >= 0 && days <= 3))
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeFocus(
                child: SafeArea(
                  minimum: const EdgeInsets.all(16),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 380,
                      ),
                      child: _notice(context, days ?? 0),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  List<String> _expiredMessages(Locale locale) {
    switch (locale.languageCode) {
      case 'pt':
        return [
          'SUBSCRIÇÃO EXPIRADA',
          'A sua subscrição terminou.',
          'Contacte o administrador para renovar.',
          'A aguardar renovação automática…',
        ];

      case 'es':
        return [
          'SUSCRIPCIÓN VENCIDA',
          'Su suscripción ha vencido.',
          'Contacte con el administrador para renovar.',
          'Esperando la renovación automática…',
        ];

      case 'fr':
        return [
          'ABONNEMENT EXPIRÉ',
          'Votre abonnement a expiré.',
          'Contactez votre administrateur pour renouveler.',
          'En attente du renouvellement automatique…',
        ];

      case 'de':
        return [
          'ABONNEMENT ABGELAUFEN',
          'Ihr Abonnement ist abgelaufen.',
          'Wenden Sie sich zur Verlängerung an den Administrator.',
          'Automatische Verlängerung wird erwartet…',
        ];

      case 'it':
        return [
          'ABBONAMENTO SCADUTO',
          'Il suo abbonamento è scaduto.',
          'Contatti l’amministratore per il rinnovo.',
          'In attesa del rinnovo automatico…',
        ];

      case 'nl':
        return [
          'ABONNEMENT VERLOPEN',
          'Uw abonnement is verlopen.',
          'Neem contact op met de beheerder om te verlengen.',
          'Wachten op automatische verlenging…',
        ];

      default:
        return [
          'SUBSCRIPTION EXPIRED',
          'Your subscription has expired.',
          'Contact your administrator to renew.',
          'Waiting for automatic renewal…',
        ];
    }
  }

  // Do not mount the navigation subtree while expired.
  // Its routes and playback widgets are disposed,
  // rather than merely covered by a banner.
  Widget _expiredScreen(BuildContext context) {
    final messages = _expiredMessages(
      Localizations.localeOf(context),
    );

    final mac = fixedMac?.trim() ?? '';

    return Material(
      color: const Color(0xFF0A0A0A),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 650,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/logo.png',
                    width: 72,
                    height: 72,
                    fit: BoxFit.contain,
                  ),

                  const Text(
                    'TVAllstream',
                    style: TextStyle(
                      color: gold,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 16),

                  const Icon(
                    Icons.event_busy,
                    color: gold,
                    size: 42,
                  ),

                  const SizedBox(height: 12),

                  Text(
                    messages[0],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Text(
                    messages[1],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    messages[2],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                    ),
                  ),

                  // Display the existing fixed device MAC.
                  // Never generate a new identity here.
                  if (mac.isNotEmpty) ...[
                    const SizedBox(height: 16),

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF141414),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: gold),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'MAC ADDRESS',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),

                          const SizedBox(height: 6),

                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              mac.toUpperCase(),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: gold,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  const Divider(
                    color: Color(0xFF665522),
                  ),

                  const SizedBox(height: 12),

                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: gold,
                      strokeWidth: 2,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Text(
                    messages[3],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: gold,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<String> _renewedMessages(Locale locale) {
    switch (locale.languageCode) {
      case 'pt':
        return [
          'SUBSCRIÇÃO RENOVADA',
          'A sua subscrição foi atualizada com sucesso.',
          'Obrigado pela sua preferência.',
        ];

      case 'es':
        return [
          'SUSCRIPCIÓN RENOVADA',
          'Su suscripción se ha actualizado correctamente.',
          'Gracias por su confianza.',
        ];

      case 'fr':
        return [
          'ABONNEMENT RENOUVELÉ',
          'Votre abonnement a été mis à jour.',
          'Merci de votre confiance.',
        ];

      case 'de':
        return [
          'ABONNEMENT VERLÄNGERT',
          'Ihr Abonnement wurde erfolgreich aktualisiert.',
          'Vielen Dank für Ihr Vertrauen.',
        ];

      case 'it':
        return [
          'ABBONAMENTO RINNOVATO',
          'Il suo abbonamento è stato aggiornato.',
          'Grazie per la fiducia.',
        ];

      case 'nl':
        return [
          'ABONNEMENT VERLENGD',
          'Uw abonnement is bijgewerkt.',
          'Bedankt voor uw vertrouwen.',
        ];

      default:
        return [
          'SUBSCRIPTION RENEWED',
          'Your subscription has been updated successfully.',
          'Thank you for choosing us.',
        ];
    }
  }

  Widget _notice(BuildContext context, int days) {
    final locale = Localizations.localeOf(context);

    final messages = renewed
        ? _renewedMessages(locale)
        : _messages(locale, days);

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
            Row(
              children: [
                Icon(
                  renewed
                      ? Icons.check_circle
                      : Icons.warning_amber_rounded,
                  color: renewed
                      ? Colors.greenAccent
                      : gold,
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    messages[0],
                    style: const TextStyle(
                      color: gold,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              messages[1],
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              messages[2],
              style: const TextStyle(
                color: gold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
