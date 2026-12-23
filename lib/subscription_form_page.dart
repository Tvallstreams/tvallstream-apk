import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'subscription_registration_service.dart';

class SubscriptionFormPage extends StatefulWidget {
  final String? initialTitle;
  final String? initialDns;
  final String? initialUsername;
  final String? initialPassword;
  final int? subscriptionId;

  const SubscriptionFormPage({
    super.key,
    this.initialTitle,
    this.initialDns,
    this.initialUsername,
    this.initialPassword,
    this.subscriptionId,
  });

  @override
  State<SubscriptionFormPage> createState() => _SubscriptionFormPageState();
}

class _SubscriptionFormPageState extends State<SubscriptionFormPage> {
  static const gold = Color(0xFFF0C778);
  static const background = Color(0xFF080808);

  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();

  final _dns = TextEditingController();
  final _registration = const SubscriptionRegistrationService();

  bool _saving = false;

  List<String> get _labels {
    switch (Localizations.localeOf(context).languageCode) {
      case 'pt':
        return [
          'Adicionar subscrição',
          'Editar subscrição',
          'Nome',
          'Selecionar DNS',
          'Utilizador',
          'Password',
          'Guardar',
          'Cancelar',
          'Campo obrigatório',
          'Credenciais inválidas ou subscrição indisponível',
          'Serviço temporariamente indisponível',
          'Tentar novamente',
          'Nenhum DNS disponível',
        ];
      case 'es':
        return [
          'Añadir suscripción',
          'Editar suscripción',
          'Nombre',
          'Seleccionar DNS',
          'Usuario',
          'Contraseña',
          'Guardar',
          'Cancelar',
          'Campo obligatorio',
          'Credenciales inválidas o suscripción no disponible',
          'Servicio temporalmente no disponible',
          'Reintentar',
          'Ningún DNS disponible',
        ];
      case 'fr':
        return [
          'Ajouter un abonnement',
          'Modifier un abonnement',
          'Nom',
          'Sélectionner DNS',
          'Utilisateur',
          'Mot de passe',
          'Enregistrer',
          'Annuler',
          'Champ obligatoire',
          'Identifiants invalides ou abonnement indisponible',
          'Service temporairement indisponible',
          'Réessayer',
          'Aucun DNS disponible',
        ];
      case 'de':
        return [
          'Abonnement hinzufügen',
          'Abonnement bearbeiten',
          'Name',
          'DNS auswählen',
          'Benutzername',
          'Passwort',
          'Speichern',
          'Abbrechen',
          'Pflichtfeld',
          'Ungültige Zugangsdaten oder Abonnement nicht verfügbar',
          'Dienst vorübergehend nicht verfügbar',
          'Erneut versuchen',
          'Kein DNS verfügbar',
        ];
      case 'it':
        return [
          'Aggiungi abbonamento',
          'Modifica abbonamento',
          'Nome',
          'Seleziona DNS',
          'Utente',
          'Password',
          'Salva',
          'Annulla',
          'Campo obbligatorio',
          'Credenziali non valide o abbonamento non disponibile',
          'Servizio temporaneamente non disponibile',
          'Riprova',
          'Nessun DNS disponibile',
        ];
      case 'nl':
        return [
          'Abonnement toevoegen',
          'Abonnement bewerken',
          'Naam',
          'DNS selecteren',
          'Gebruikersnaam',
          'Wachtwoord',
          'Opslaan',
          'Annuleren',
          'Verplicht veld',
          'Ongeldige gegevens of abonnement niet beschikbaar',
          'Dienst tijdelijk niet beschikbaar',
          'Opnieuw proberen',
          'Geen DNS beschikbaar',
        ];
      default:
        return [
          'Add Subscription',
          'Edit Subscription',
          'Name',
          'Select DNS',
          'Username',
          'Password',
          'Save',
          'Cancel',
          'Required field',
          'Invalid credentials or subscription unavailable',
          'Service temporarily unavailable',
          'Retry',
          'No DNS available',
        ];
    }
  }

  @override
  void initState() {
    super.initState();

    _title.text = widget.initialTitle ?? '';
    _username.text = widget.initialUsername ?? '';
    _password.text = widget.initialPassword ?? '';

    _dns.text = widget.initialDns ?? '';
  }

  @override
  void dispose() {
    _password.clear();
    _title.dispose();
    _username.dispose();
    _password.dispose();
    _dns.dispose();
    super.dispose();
  }

  String? _required(String? value) {
    return value == null || value.trim().isEmpty ? _labels[8] : null;
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() => _saving = true);

    try {
      final result = await _registration.save(
        subscriptionId: widget.subscriptionId,
        title: _title.text,
        dnsUrl: _dns.text.trim(),
        username: _username.text.trim(),
        password: _password.text,
      );

      if (!mounted) return;

      if (result == SubscriptionRegistrationStatus.saved) {
        _password.clear();
        Navigator.pop(context, true);
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result == SubscriptionRegistrationStatus.rejected
                ? _labels[9]
                : _labels[10],
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Widget _remoteField(Widget child) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.select): () {
          SystemChannels.textInput.invokeMethod<void>('TextInput.show');
        },
        const SingleActivator(LogicalKeyboardKey.enter): () {
          SystemChannels.textInput.invokeMethod<void>('TextInput.show');
        },
      },
      child: child,
    );
  }

  InputDecoration _decoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: gold),
      filled: true,
      fillColor: const Color(0xFF171717),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFB48B4A)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFFFDF88), width: 3),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  ButtonStyle get _buttonStyle => ButtonStyle(
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused) ? Colors.black : gold,
    ),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.focused) ? gold : const Color(0xFF171717),
    ),
    side: WidgetStateProperty.resolveWith(
      (states) => BorderSide(
        color: states.contains(WidgetState.focused)
            ? const Color(0xFFFFDF88)
            : const Color(0xFFB48B4A),
        width: states.contains(WidgetState.focused) ? 3 : 1,
      ),
    ),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 24, vertical: 16),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final labels = _labels;

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: background,
          foregroundColor: gold,
          centerTitle: true,
          title: Text(widget.initialTitle == null ? labels[0] : labels[1]),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Form(
                key: _form,
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(24),
                  children: [
                    _remoteField(
                      TextFormField(
                        controller: _title,

                        enabled: !_saving,
                        autofocus: false,
                        style: const TextStyle(color: Colors.white),
                        decoration: _decoration(labels[2]),
                        validator: _required,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _remoteField(
                      TextFormField(
                        controller: _username,

                        enabled: !_saving,
                        autocorrect: false,
                        style: const TextStyle(color: Colors.white),
                        decoration: _decoration(labels[4]),
                        validator: _required,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _remoteField(
                      TextFormField(
                        controller: _password,

                        enabled: !_saving,
                        obscureText: false,
                        autocorrect: false,
                        enableSuggestions: false,
                        style: const TextStyle(color: Colors.white),
                        decoration: _decoration(labels[5]),
                        validator: _required,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _remoteField(
                      TextFormField(
                        controller: _dns,

                        enabled: !_saving,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        enableSuggestions: false,
                        style: const TextStyle(color: Colors.white),
                        decoration: _decoration('DNS / URL'),
                        validator: _required,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_saving)
                      const Center(
                        child: CircularProgressIndicator(color: gold),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              style: _buttonStyle,
                              autofocus: true,
                              onPressed: () => Navigator.pop(context),
                              child: Text(labels[7]),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextButton(
                              style: _buttonStyle,
                              onPressed: _save,
                              child: Text(labels[6]),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
