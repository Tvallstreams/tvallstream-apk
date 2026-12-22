import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'additional_subscription_service.dart';
import 'subscription_form_page.dart';

import 'subscription_selection_service.dart';
import 'subscription_selection_storage.dart';
import 'subscription_sync_service.dart';
import 'active_subscription_service.dart';
import 'device_identity.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SubscriptionsPage extends StatefulWidget {
  const SubscriptionsPage({super.key});

  @override
  State<SubscriptionsPage> createState() =>
      _SubscriptionsPageState();
}

class _SubscriptionsPageState
    extends State<SubscriptionsPage> {
  static const gold = Color(0xFFF0C778);
  static const background = Color(0xFF080808);

  final _service = const AdditionalSubscriptionService();

  String _displayTitle(AdditionalSubscription item) =>
      item.title;

  List<AdditionalSubscription> _items = [];
  bool _loading = true;
  bool _failed = false;
  bool _selecting = false;
  int? _selectedId;

  final _selectionService =
      const SubscriptionSelectionService();

  final _selectionStorage =
      const SubscriptionSelectionStorage();

  String get _selectLabel {
    switch (Localizations.localeOf(context).languageCode) {
      case 'pt': return 'Selecionar';
      case 'es': return 'Seleccionar';
      case 'fr': return 'Sélectionner';
      case 'de': return 'Auswählen';
      case 'it': return 'Seleziona';
      case 'nl': return 'Selecteren';
      default: return 'Select';
    }
  }

  String get _primaryLabel {
    switch (Localizations.localeOf(context).languageCode) {
      case 'pt': return 'Subscrição principal';
      case 'es': return 'Suscripción principal';
      case 'fr': return 'Abonnement principal';
      case 'de': return 'Hauptabonnement';
      case 'it': return 'Abbonamento principale';
      case 'nl': return 'Hoofdabonnement';
      default: return 'Primary subscription';
    }
  }

  Future<void> _selectPrimary() async {
    if (!mounted || _loading || _selecting) return;

    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;

    if (uid == null) return;

    setState(() => _selecting = true);

    try {
      await _selectionStorage.selectPrimary(uid);

      if (!mounted ||
          client.auth.currentUser?.id != uid) return;

      setState(() => _selectedId = null);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_labels[2])),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _selecting = false);
      }
    }
  }

  Widget _primaryCard() {
    final selected = _selectedId == null;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF171717),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selected
              ? gold
              : const Color(0xFFB48B4A),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _primaryLabel,
              style: const TextStyle(
                color: gold,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          OutlinedButton.icon(
            onPressed: (_selecting || selected)
                ? null
                : _selectPrimary,
            style: OutlinedButton.styleFrom(
              foregroundColor: gold,
              side: const BorderSide(color: gold),
            ),
            icon: Icon(
              selected
                  ? Icons.check_circle
                  : Icons.play_arrow,
              color: gold,
            ),
            label: Text(_selectLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _selectItem(
    AdditionalSubscription item,
  ) async {
    if (!mounted || _loading || _selecting) return;

    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;

    if (uid == null) return;

    setState(() => _selecting = true);

    try {
      final result = await _selectionService.select(
        subscriptionId: item.id,
      );

      if (!mounted ||
          client.auth.currentUser?.id != uid) return;

      if (result == SubscriptionSelectionStatus.selected) {
        setState(() => _selectedId = item.id);
        Navigator.of(context).pop(true);
        return;
      }

      final pt =
          Localizations.localeOf(context).languageCode == 'pt';

      final message = switch (result) {
        SubscriptionSelectionStatus.credentialsRequired =>
          pt ? 'Introduza as credenciais em Editar.'
             : 'Enter your credentials using Edit.',
        SubscriptionSelectionStatus.expired =>
          pt ? 'Subscrição expirada.'
             : 'Subscription expired.',
        SubscriptionSelectionStatus.rejected =>
          pt ? 'Subscrição não autorizada.'
             : 'Subscription not authorized.',
        _ => pt ? 'Ligação indisponível. Tente novamente.'
                : 'Connection unavailable. Try again.',
      };

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) {
        setState(() => _selecting = false);
      }
    }
  }

  List<String> get _labels {
    switch (Localizations.localeOf(context).languageCode) {
      case 'pt':
        return ['Subscrições', 'Nenhuma subscrição adicional',
          'Tentar novamente', 'Validade'];
      case 'es':
        return ['Suscripciones', 'Sin suscripciones adicionales',
          'Reintentar', 'Vencimiento'];
      case 'fr':
        return ['Abonnements', 'Aucun abonnement supplémentaire',
          'Réessayer', 'Expiration'];
      case 'de':
        return ['Abonnements', 'Keine weiteren Abonnements',
          'Erneut versuchen', 'Gültigkeit'];
      case 'it':
        return ['Abbonamenti', 'Nessun abbonamento aggiuntivo',
          'Riprova', 'Scadenza'];
      case 'nl':
        return ['Abonnementen', 'Geen extra abonnementen',
          'Opnieuw proberen', 'Vervaldatum'];
      default:
        return ['Subscriptions', 'No additional subscriptions',
          'Retry', 'Expiry'];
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
      _items = [];
    });

    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser?.id;

      if (uid == null) {
        throw StateError('Session unavailable');
      }

      final selectedId = await _selectionStorage.read(uid);
      final items = await _service.list();


      if (!mounted) return;

      if (client.auth.currentUser?.id != uid) {
        throw StateError('Session changed');
      }

      setState(() {
        _items = items;
        _selectedId = selectedId;

      });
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

  String get _addLabel {
    switch (Localizations.localeOf(context).languageCode) {
      case 'pt': return 'Adicionar';
      case 'es': return 'Añadir';
      case 'fr': return 'Ajouter';
      case 'de': return 'Hinzufügen';
      case 'it': return 'Aggiungi';
      case 'nl': return 'Toevoegen';
      default: return 'Add';
    }
  }

  Future<void> _openAdd() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const SubscriptionFormPage(),
      ),
    );

    if (mounted && saved == true) {
      await _load();
    }
  }

  String get _editLabel {
    switch (Localizations.localeOf(context).languageCode) {
      case 'pt': return 'Editar';
      case 'es': return 'Editar';
      case 'fr': return 'Modifier';
      case 'de': return 'Bearbeiten';
      case 'it': return 'Modifica';
      case 'nl': return 'Bewerken';
      default: return 'Edit';
    }
  }

  Future<void> _openEdit(AdditionalSubscription item) async {
    if (!mounted || _loading || _selecting) return;

    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;

    if (uid == null) return;

    setState(() => _selecting = true);

    try {
      final mac = await DeviceIdentity.getFixedMac();

      if (!mounted ||
          client.auth.currentUser?.id != uid) return;

      if (mac == null || mac.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_labels[2])),
        );
        return;
      }

      final synced = await const SubscriptionSyncService().fetch(
        uid: uid,
        mac: mac,
        subscriptionId: item.id,
      );

      if (!mounted ||
          client.auth.currentUser?.id != uid) return;

      final active = synced.subscription;

      if (synced.status != ActiveSubscriptionStatus.active ||
          active == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_labels[2])),
        );
        return;
      }

      final status =
          await const ActiveSubscriptionService().check(active);

      if (!mounted ||
          client.auth.currentUser?.id != uid) return;

      if (status != ActiveSubscriptionStatus.active) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_labels[2])),
        );
        return;
      }

      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => SubscriptionFormPage(
            initialTitle: synced.title ?? item.title,
            initialDns: active.dnsUrl,
            initialUsername: active.username,
            initialPassword: active.password,
            subscriptionId: item.id,
          ),
        ),
      );

      if (mounted &&
          client.auth.currentUser?.id == uid &&
          saved == true) {
        await _load();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_labels[2])),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _selecting = false);
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    final labels = _labels;

    return PopScope(
      canPop: !_selecting,
      child: CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(
          LogicalKeyboardKey.escape,
        ): () {
          if (!_selecting) Navigator.maybePop(context);
        },
        const SingleActivator(
          LogicalKeyboardKey.goBack,
        ): () {
          if (!_selecting) Navigator.maybePop(context);
        },
      },
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          automaticallyImplyLeading: !_selecting,
          backgroundColor: background,
          foregroundColor: gold,
          centerTitle: true,
          title: Text(labels[0]),
          actions: [
            TextButton.icon(
              onPressed: (_loading || _selecting) ? null : _openAdd,
              style: ButtonStyle(
                foregroundColor:
                    const WidgetStatePropertyAll(gold),
                backgroundColor:
                    WidgetStateProperty.resolveWith(
                  (states) =>
                      states.contains(WidgetState.focused)
                          ? const Color(0xFF24211B)
                          : const Color(0xFF171717),
                ),
                side: WidgetStateProperty.resolveWith(
                  (states) => BorderSide(
                    color: states.contains(WidgetState.focused)
                        ? const Color(0xFFFFDF88)
                        : const Color(0xFFB48B4A),
                    width: states.contains(WidgetState.focused)
                        ? 2 : 1,
                  ),
                ),
              ),
              icon: const Icon(Icons.add),
              label: Text(_addLabel),
            ),
            const SizedBox(width: 8),
            IconButton(
              autofocus: true,
              tooltip: labels[2],
              onPressed: (_loading || _selecting) ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(
          child: (_loading || _selecting)
              ? const Center(
                  child: CircularProgressIndicator(color: gold),
                )
              : _failed
                  ? Center(
                      child: OutlinedButton(
                        autofocus: true,
                        onPressed: _load,
                        child: Text(
                          labels[2],
                          style: const TextStyle(color: gold),
                        ),
                      ),
                    )
                  : Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: 750,
                            ),
                            child: ListView.separated(
                              padding: const EdgeInsets.all(20),
                              itemCount: _items.length + 1,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                if (index == 0) {
                                  return _primaryCard();
                                }

                                final item = _items[index - 1];
                                final selected = _selectedId == item.id;

                                return Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF171717),
                                    borderRadius:
                                        BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFFB48B4A),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              _displayTitle(item),
                                              style: const TextStyle(
                                                color: gold,
                                                fontSize: 20,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          TextButton.icon(
                                            onPressed: (_selecting || selected)
                                                ? null
                                                : () => _selectItem(item),
                                            style: ButtonStyle(
                                              foregroundColor:
                                                  const WidgetStatePropertyAll(gold),
                                              backgroundColor:
                                                  WidgetStateProperty.resolveWith(
                                                (states) =>
                                                    states.contains(WidgetState.focused)
                                                        ? const Color(0xFF24211B)
                                                        : const Color(0xFF171717),
                                              ),
                                              side: WidgetStateProperty.resolveWith(
                                                (states) => BorderSide(
                                                  color: states.contains(WidgetState.focused)
                                                      ? const Color(0xFFFFDF88)
                                                      : const Color(0xFFB48B4A),
                                                  width: states.contains(WidgetState.focused)
                                                      ? 2 : 1,
                                                ),
                                              ),
                                            ),
                                            icon: Icon(
                                              selected
                                                  ? Icons.check_circle
                                                  : Icons.play_arrow,
                                              color: gold,
                                            ),
                                            label: Text(_selectLabel),
                                          ),
                                          const SizedBox(width: 8),
                                          TextButton.icon(
                                            onPressed: _selecting
                                                ? null
                                                : () => _openEdit(item),
                                            style: ButtonStyle(
                                              foregroundColor:
                                                  const WidgetStatePropertyAll(gold),
                                              backgroundColor:
                                                  WidgetStateProperty.resolveWith(
                                                (states) =>
                                                    states.contains(WidgetState.focused)
                                                        ? const Color(0xFF24211B)
                                                        : const Color(0xFF171717),
                                              ),
                                              side: WidgetStateProperty.resolveWith(
                                                (states) => BorderSide(
                                                  color: states.contains(WidgetState.focused)
                                                      ? const Color(0xFFFFDF88)
                                                      : const Color(0xFFB48B4A),
                                                  width: states.contains(WidgetState.focused)
                                                      ? 2 : 1,
                                                ),
                                              ),
                                            ),
                                            icon: const Icon(Icons.edit_outlined),
                                            label: Text(_editLabel),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        item.dnsUrl,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                        ),
                                      ),
                                      Text(
                                        item.username,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                        ),
                                      ),

                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
        ),
      ),
      ),
    );
  }
}
