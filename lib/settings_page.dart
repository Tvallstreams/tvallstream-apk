// settings_page.dart - BUILD 245 ANDROID
// TVAllstream - Black & Gold settings.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'language_selector.dart';
import 'stream_settings.dart';
import 'parental_control.dart';
import 'pin_dialog.dart';
import 'subscriptions_page.dart';
import 'auto_start_service.dart';
import 'dart:io';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const gold = Color(0xFFF0C778);
  static const background = Color(0xFF080808);

  final _stream = StreamSettings.instance;
  final _parental = ParentalControl.instance;

  bool _loading = true;
  bool _busy = false;
  bool _failed = false;
  bool _autoStartEnabled = false;
  bool _autoStartAvailable = false;

  final _autoStart = const AutoStartService();

  String get _autoStartLabel {
    return switch (Localizations.localeOf(context).languageCode) {
      'pt' => 'Arranque autom\u00e1tico',
      'es' => 'Inicio autom\u00e1tico',
      'fr' => 'D\u00e9marrage automatique',
      'de' => 'Automatischer Start',
      'it' => 'Avvio automatico',
      'nl' => 'Automatisch starten',
      _ => 'Auto Start',
    };
  }

  Future<void> _toggleAutoStart() async {
    if (_busy || !_autoStartAvailable) return;

    setState(() => _busy = true);

    try {
      final enabled = !_autoStartEnabled;
      await _autoStart.setEnabled(enabled);

      if (mounted) {
        setState(() => _autoStartEnabled = enabled);
      }
    } catch (_) {
      if (mounted) _message(_labels[12]);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<String> get _labels {
    switch (Localizations.localeOf(context).languageCode) {
      case 'pt':
        return [
          'CONFIGURAÇÕES',
          'Controlo parental',
          'Formato de reprodução LIVE',
          'Idioma',
          'Ativar controlo parental',
          'Alterar PIN',
          'Novo PIN',
          'Confirmar novo PIN',
          'PIN alterado',
          'Os PIN não coincidem',
          'Cancelar',
          'Guardar',
          'Erro',
          'Tentar novamente',
          'Ativado',
          'Desativado',
          'Subscrições',
        ];
      case 'es':
        return [
          'CONFIGURACIÓN',
          'Control parental',
          'Formato de transmisión LIVE',
          'Idioma',
          'Activar control parental',
          'Cambiar PIN',
          'Nuevo PIN',
          'Confirmar nuevo PIN',
          'PIN cambiado',
          'Los PIN no coinciden',
          'Cancelar',
          'Guardar',
          'Error',
          'Reintentar',
          'Activado',
          'Desactivado',
          'Suscripciones',
        ];
      case 'fr':
        return [
          'PARAMÈTRES',
          'Contrôle parental',
          'Format du flux LIVE',
          'Langue',
          'Activer le contrôle parental',
          'Modifier le PIN',
          'Nouveau PIN',
          'Confirmer le PIN',
          'PIN modifié',
          'Les PIN ne correspondent pas',
          'Annuler',
          'Enregistrer',
          'Erreur',
          'Réessayer',
          'Activé',
          'Désactivé',
          'Abonnements',
        ];
      case 'de':
        return [
          'EINSTELLUNGEN',
          'Kindersicherung',
          'LIVE-Streamformat',
          'Sprache',
          'Kindersicherung aktivieren',
          'PIN ändern',
          'Neue PIN',
          'PIN bestätigen',
          'PIN geändert',
          'PIN stimmt nicht überein',
          'Abbrechen',
          'Speichern',
          'Fehler',
          'Erneut versuchen',
          'Aktiviert',
          'Deaktiviert',
          'Abonnements',
        ];
      case 'it':
        return [
          'IMPOSTAZIONI',
          'Controllo parentale',
          'Formato streaming LIVE',
          'Lingua',
          'Attiva controllo parentale',
          'Modifica PIN',
          'Nuovo PIN',
          'Conferma PIN',
          'PIN modificato',
          'I PIN non coincidono',
          'Annulla',
          'Salva',
          'Errore',
          'Riprova',
          'Attivato',
          'Disattivato',
          'Abbonamenti',
        ];
      case 'nl':
        return [
          'INSTELLINGEN',
          'Ouderlijk toezicht',
          'LIVE-streamformaat',
          'Taal',
          'Ouderlijk toezicht inschakelen',
          'PIN wijzigen',
          'Nieuwe PIN',
          'Bevestig PIN',
          'PIN gewijzigd',
          'PIN komt niet overeen',
          'Annuleren',
          'Opslaan',
          'Fout',
          'Opnieuw proberen',
          'Ingeschakeld',
          'Uitgeschakeld',
          'Abonnementen',
        ];
      default:
        return [
          'SETTINGS',
          'Parental Control',
          'Live Stream Format',
          'Language',
          'Enable parental control',
          'Change PIN',
          'New PIN',
          'Confirm new PIN',
          'PIN changed',
          'PIN codes do not match',
          'Cancel',
          'Save',
          'Error',
          'Retry',
          'Enabled',
          'Disabled',
          'Subscriptions',
        ];
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      await _stream.load();
      await _parental.load();

      if (Platform.isAndroid) {
        try {
          _autoStartEnabled = await _autoStart.read();
          _autoStartAvailable = true;
        } catch (_) {
          _autoStartAvailable = false;
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _failed = true);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  ButtonStyle get _buttonStyle => ButtonStyle(
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? const Color(0xFF94908A)
          : states.contains(WidgetState.focused)
          ? const Color(0xFFFFE0A0)
          : gold,
    ),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? const Color(0xFF24211B)
          : const Color(0xFF171717),
    ),
    side: WidgetStateProperty.resolveWith(
      (states) => BorderSide(
        color: states.contains(WidgetState.focused)
            ? const Color(0xFFFFDF88)
            : const Color(0xFFB48B4A),
        width: states.contains(WidgetState.focused) ? 2 : 1,
      ),
    ),
    elevation: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused) ? 5.0 : 0.0,
    ),
    shadowColor: const WidgetStatePropertyAll(Color(0x66F0C778)),
    overlayColor: const WidgetStatePropertyAll(Color(0x12F0C778)),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );

  Future<void> _chooseFormat() async {
    if (_busy) return;

    setState(() => _busy = true);

    try {
      final selected = await showDialog<LiveStreamFormat>(
        context: context,
        builder: (dialogContext) {
          var format = _stream.format;

          return StatefulBuilder(
            builder: (context, update) => AlertDialog(
              backgroundColor: const Color(0xFF171717),
              title: Text(_labels[2], style: const TextStyle(color: gold)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RadioListTile<LiveStreamFormat>(
                    autofocus: true,
                    activeColor: gold,
                    title: const Text('MPEG-TS (.ts)'),
                    value: LiveStreamFormat.mpegTs,
                    groupValue: format,
                    onChanged: (value) {
                      if (value != null) {
                        update(() => format = value);
                      }
                    },
                  ),
                  RadioListTile<LiveStreamFormat>(
                    activeColor: gold,
                    title: const Text('HLS (.m3u8)'),
                    value: LiveStreamFormat.hls,
                    groupValue: format,
                    onChanged: (value) {
                      if (value != null) {
                        update(() => format = value);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  style: _buttonStyle,
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(_labels[10]),
                ),
                TextButton(
                  style: _buttonStyle,
                  onPressed: () => Navigator.pop(dialogContext, format),
                  child: Text(_labels[11]),
                ),
              ],
            ),
          );
        },
      );

      if (!mounted || selected == null) return;

      await _stream.setFormat(selected);
    } catch (_) {
      if (mounted) _message(_labels[12]);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePin() async {
    final current = await showPinDialog(context);

    if (!mounted || current == null) return;

    final next = await showPinDialog(context, title: _labels[6], verify: false);

    if (!mounted || next == null) return;

    final confirm = await showPinDialog(
      context,
      title: _labels[7],
      verify: false,
    );

    if (!mounted || confirm == null) return;

    if (next != confirm) {
      _message(_labels[9]);
      return;
    }

    final changed = await _parental.changePin(current, next);

    if (!mounted) return;

    _message(changed ? _labels[8] : _labels[12]);
  }

  Future<void> _openParental() async {
    if (_busy) return;

    setState(() => _busy = true);

    try {
      final pin = await showPinDialog(context);

      if (!mounted || pin == null) return;

      final action = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFF171717),
          title: Text(_labels[1], style: const TextStyle(color: gold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextButton(
                autofocus: true,
                style: _buttonStyle,
                onPressed: () => Navigator.pop(dialogContext, 'toggle'),
                child: Text(
                  '${_labels[4]}: '
                  '${_parental.enabled ? _labels[14] : _labels[15]}',
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                style: _buttonStyle,
                onPressed: () => Navigator.pop(dialogContext, 'pin'),
                child: Text(_labels[5]),
              ),
            ],
          ),
          actions: [
            TextButton(
              style: _buttonStyle,
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(_labels[10]),
            ),
          ],
        ),
      );

      if (!mounted || action == null) return;

      if (action == 'toggle') {
        final changed = await _parental.setEnabled(!_parental.enabled, pin);

        if (!changed && mounted) {
          _message(_labels[12]);
        }
      } else if (action == 'pin') {
        await _changePin();
      }
    } catch (_) {
      if (mounted) _message(_labels[12]);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _menuItem({
    required String title,
    required IconData icon,
    required VoidCallback? onPressed,
    String? subtitle,
    bool autofocus = false,
  }) {
    return TextButton(
      autofocus: autofocus,
      style: _buttonStyle,
      onPressed: onPressed,
      child: Row(
        children: [
          Icon(icon, size: 30),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(fontSize: 13)),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final labels = _labels;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(
          LogicalKeyboardKey.escape,
          includeRepeats: false,
        ): () {
          if (!_busy) Navigator.maybePop(context);
        },
        const SingleActivator(
          LogicalKeyboardKey.goBack,
          includeRepeats: false,
        ): () {
          if (!_busy) Navigator.maybePop(context);
        },
      },
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: background,
          foregroundColor: gold,
          centerTitle: true,
          title: Text(labels[0]),
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: gold))
              : _failed
              ? Center(
                  child: TextButton(
                    autofocus: true,
                    style: _buttonStyle,
                    onPressed: _load,
                    child: Text(labels[13]),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 650),
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(20),
                      children: [
                        _menuItem(
                          title: labels[1],
                          icon: Icons.shield_outlined,
                          autofocus: true,
                          subtitle: _parental.enabled ? labels[14] : labels[15],
                          onPressed: _busy ? null : _openParental,
                        ),
                        const SizedBox(height: 14),
                        _menuItem(
                          title: labels[2],
                          icon: Icons.live_tv,
                          subtitle: _stream.label,
                          onPressed: _busy ? null : _chooseFormat,
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF24211B),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFB48B4A)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.language, color: gold, size: 30),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Text(
                                  labels[3],
                                  style: const TextStyle(
                                    color: gold,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const LanguageSelector(),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),
                        if (Platform.isAndroid) ...[
                          _menuItem(
                            title: _autoStartLabel,
                            icon: Icons.power_settings_new,
                            subtitle: _autoStartAvailable
                                ? (_autoStartEnabled ? 'ON' : 'OFF')
                                : labels[12],
                            onPressed: (_busy || !_autoStartAvailable)
                                ? null
                                : _toggleAutoStart,
                          ),
                          const SizedBox(height: 14),
                        ],
                        _menuItem(
                          title: labels[16],
                          icon: Icons.playlist_play,
                          onPressed: _busy
                              ? null
                              : () async {
                                  final changed = await Navigator.of(context)
                                      .push<bool>(
                                        MaterialPageRoute<bool>(
                                          builder: (_) =>
                                              const SubscriptionsPage(),
                                        ),
                                      );

                                  if (!mounted) return;

                                  if (changed == true) {
                                    Navigator.of(context).pop(true);
                                  }
                                },
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
