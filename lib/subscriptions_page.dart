import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'subscription_management_service.dart';
import 'subscription_form_page.dart';
import 'subscription_selection_service.dart';
import 'subscription_selection_storage.dart';

class SubscriptionsPage extends StatefulWidget {
  const SubscriptionsPage({super.key});

  @override
  State<SubscriptionsPage> createState() => _SubscriptionsPageState();
}

class _SubscriptionsPageState extends State<SubscriptionsPage> {
  static const gold = Color(0xFFF0C778);
  static const background = Color(0xFF080808);

  final _service = const SubscriptionManagementService();
  final _selection = const SubscriptionSelectionService();
  final _storage = const SubscriptionSelectionStorage();

  List<ManagedSubscription> _items = [];
  bool _loading = true;
  bool _failed = false;
  bool _busy = false;
  int _selectedId = 0;

  String _label(String pt, String en) {
    final language = Localizations.localeOf(context).languageCode;

    const translations = <String, List<String>>{
      'Subscription not activated': [
        'Subscrição não ativada',
        'Suscripción no activada',
        'Abonnement non activé',
        'Abonnement nicht aktiviert',
        'Abbonamento non attivato',
        'Abonnement niet geactiveerd',
      ],
      'Subscription expired': [
        'Subscrição expirada',
        'Suscripción caducada',
        'Abonnement expiré',
        'Abonnement abgelaufen',
        'Abbonamento scaduto',
        'Abonnement verlopen',
      ],
      'Subscription inactive': [
        'Subscrição desativada',
        'Suscripción desactivada',
        'Abonnement désactivé',
        'Abonnement deaktiviert',
        'Abbonamento disattivato',
        'Abonnement gedeactiveerd',
      ],
      'Service unavailable': [
        'Serviço indisponível',
        'Servicio no disponible',
        'Service indisponible',
        'Dienst nicht verfügbar',
        'Servizio non disponibile',
        'Dienst niet beschikbaar',
      ],
      'Activated': [
        'Ativada',
        'Activada',
        'Activé',
        'Aktiviert',
        'Attivato',
        'Geactiveerd',
      ],
      'Deactivated': [
        'Desativada',
        'Desactivada',
        'Désactivé',
        'Deaktiviert',
        'Disattivato',
        'Gedeactiveerd',
      ],
      'Name': ['Nome', 'Nombre', 'Nom', 'Name', 'Nome', 'Naam'],
      'Edit': [
        'Editar',
        'Editar',
        'Modifier',
        'Bearbeiten',
        'Modifica',
        'Bewerken',
      ],
      'Selected': [
        'Selecionada',
        'Seleccionada',
        'Sélectionné',
        'Ausgewählt',
        'Selezionato',
        'Geselecteerd',
      ],
      'Select': [
        'Selecionar',
        'Seleccionar',
        'Sélectionner',
        'Auswählen',
        'Seleziona',
        'Selecteren',
      ],
      'Subscriptions': [
        'Subscrições',
        'Suscripciones',
        'Abonnements',
        'Abonnements',
        'Abbonamenti',
        'Abonnementen',
      ],
      'Add': [
        'Adicionar',
        'Añadir',
        'Ajouter',
        'Hinzufügen',
        'Aggiungi',
        'Toevoegen',
      ],
      'Retry': [
        'Tentar novamente',
        'Reintentar',
        'Réessayer',
        'Erneut versuchen',
        'Riprova',
        'Opnieuw proberen',
      ],
    };

    const languages = ['pt', 'es', 'fr', 'de', 'it', 'nl'];

    final index = languages.indexOf(language);
    final values = translations[en];

    if (index >= 0 && values != null) {
      return values[index];
    }

    return language == 'pt' ? pt : en;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;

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

      final items = await _service.list();
      final selected = await _storage.read(uid);

      if (!mounted) return;

      if (client.auth.currentUser?.id != uid) {
        throw StateError('Session changed');
      }

      setState(() {
        _items = items;
        _selectedId = selected ?? 0;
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

  Future<void> _edit([ManagedSubscription? item]) async {
    if (_busy || _loading) return;

    setState(() => _busy = true);

    try {
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => SubscriptionFormPage(
            subscriptionId: item?.id,
            initialTitle: item?.title,
            initialUsername: item?.username,
            initialPassword: item?.password,
            initialDns: item?.dnsUrl,
          ),
        ),
      );

      if (mounted && saved == true) {
        await _load();
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _delete(ManagedSubscription item) async {
    if (_busy || _loading) return;

    setState(() => _busy = true);

    try {
      final wasSelected = item.id == _selectedId;

      await _service.delete(item);

      if (wasSelected && mounted) {
        setState(() => _busy = false);
        Navigator.of(context).pop(true);
        return;
      }

      if (mounted) {
        await _load();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _label('Servico indisponivel', 'Service unavailable'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _select(ManagedSubscription item) async {
    if (!item.active || item.id < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _label(
              'Subscri\u00e7\u00e3o n\u00e3o ativada',
              'Subscription not activated',
            ),
          ),
        ),
      );
      return;
    }

    if (_busy || _loading) return;

    setState(() => _busy = true);

    try {
      final result = await _selection.select(subscriptionId: item.id);

      if (!mounted) return;

      if (result == SubscriptionSelectionStatus.selected) {
        Navigator.of(context).pop(true);
        return;
      }

      final message = switch (result) {
        SubscriptionSelectionStatus.expired => _label(
          'Subscricao expirada',
          'Subscription expired',
        ),
        SubscriptionSelectionStatus.rejected => _label(
          'Subscricao desativada',
          'Subscription inactive',
        ),
        _ => _label('Servico indisponivel', 'Service unavailable'),
      };

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  ButtonStyle get _buttonStyle => ButtonStyle(
    foregroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return Colors.grey;
      }

      return states.contains(WidgetState.focused) ? Colors.black : gold;
    }),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.focused) ? gold : const Color(0xFF171717),
    ),
    side: WidgetStateProperty.resolveWith(
      (states) => BorderSide(
        color: states.contains(WidgetState.focused)
            ? const Color(0xFFFFE9A8)
            : const Color(0xFFB48B4A),
        width: states.contains(WidgetState.focused) ? 3 : 1,
      ),
    ),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    ),
  );

  Widget _field(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: const TextStyle(color: gold, fontSize: 16),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(ManagedSubscription item) {
    final selected = item.id == _selectedId;
    final statusColor = item.active ? Colors.greenAccent : Colors.redAccent;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF171717),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFB48B4A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.title,
                  style: const TextStyle(
                    color: gold,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Icon(Icons.circle, color: statusColor, size: 14),
              const SizedBox(width: 8),
              Text(
                item.active
                    ? _label('Ativada', 'Activated')
                    : _label('Desativada', 'Deactivated'),
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _field(_label('Nome', 'Name'), item.title),
          _field('Username', item.username),
          _field('Password', item.password),
          _field('DNS / URL', item.dnsUrl),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                style: _buttonStyle,
                onPressed: _busy ? null : () => _edit(item),
                child: Text(_label('Editar', 'Edit')),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                style: _buttonStyle,
                onPressed: _busy ? null : () => _select(item),
                child: Text(
                  selected
                      ? _label('Selecionada', 'Selected')
                      : _label('Selecionar', 'Select'),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                style: _buttonStyle,
                onPressed: _busy ? null : () => _delete(item),
                child: Text(_label('Eliminar', 'Delete')),
                
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () {
            if (!_busy) Navigator.maybePop(context);
          },
          const SingleActivator(LogicalKeyboardKey.goBack): () {
            if (!_busy) Navigator.maybePop(context);
          },
        },
        child: Scaffold(
          backgroundColor: background,
          appBar: AppBar(
            backgroundColor: background,
            foregroundColor: gold,
            centerTitle: true,
            title: Text(_label('Subscricoes', 'Subscriptions')),
            actions: [
              OutlinedButton.icon(
                autofocus: true,
                style: _buttonStyle,
                onPressed: (_busy || _loading) ? null : () => _edit(),
                icon: const Icon(Icons.add),
                label: Text(_label('Adicionar', 'Add')),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                style: _buttonStyle,
                onPressed: (_busy || _loading) ? null : _load,
                child: const Icon(Icons.refresh),
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: SafeArea(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: gold))
                : _failed
                ? Center(
                    child: OutlinedButton(
                      autofocus: true,
                      style: _buttonStyle,
                      onPressed: _load,
                      child: Text(_label('Tentar novamente', 'Retry')),
                    ),
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 850),
                      child: ListView.separated(
                        padding: const EdgeInsets.all(20),
                        itemCount: _items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (_, index) => _card(_items[index]),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
