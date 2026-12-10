// catchup_page.dart - BUILD 244 ANDROID
// TVAllstream - Catch Up programme selection.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'catchup_service.dart';
import 'epg_service.dart';
import 'l10n/app_localizations.dart';

class CatchupPage extends StatefulWidget {
  final String dns;
  final String username;
  final String password;
  final dynamic channel;
  final bool Function() isAuthorized;

  const CatchupPage({
    super.key,
    required this.dns,
    required this.username,
    required this.password,
    required this.channel,
    required this.isAuthorized,
  });

  @override
  State<CatchupPage> createState() =>
      _CatchupPageState();
}

class _CatchupPageState extends State<CatchupPage> {
  static const gold = Color(0xFFFFD700);
  static const background = Color(0xFF0A0A0A);
  static const panel = Color(0xFF211D12);

  final CatchupService _service =
      const CatchupService();

  final ScrollController _dateScroll =
      ScrollController();

  final ScrollController _programmeScroll =
      ScrollController();

  Map<DateTime, List<EpgProgramme>> _groups = {};

  DateTime? _selectedDate;

  bool _loading = true;
  bool _leaving = false;

  int _generation = 0;

  String get _channelName =>
      (widget.channel['name'] ?? '').toString();

  bool get _authorized {
    try {
      return widget.isAuthorized();
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted || _leaving) return;

    final generation = ++_generation;

    setState(() {
      _loading = true;
    });

    if (!_authorized) {
      setState(() => _loading = false);
      return;
    }

    List<EpgProgramme> programmes = [];

    try {
      programmes = await _service.loadArchive(
        dns: widget.dns,
        username: widget.username,
        password: widget.password,
        channel: widget.channel,
      );
    } catch (_) {
      // Never expose server URLs or credentials.
    }

    if (!mounted ||
        _leaving ||
        generation != _generation) {
      return;
    }

    if (!_authorized) {
      setState(() {
        _groups = {};
        _selectedDate = null;
        _loading = false;
      });

      return;
    }

    final groups = _service.groupByDate(programmes);

    final dates = groups.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    setState(() {
      _groups = groups;
      _selectedDate =
          dates.isEmpty ? null : dates.first;
      _loading = false;
    });
  }

  List<String> _labels(Locale locale) {
    switch (locale.languageCode) {
      case 'pt':
        return [
          'DATAS',
          'PROGRAMAS DISPONÍVEIS',
          'Hoje',
          'Ontem',
          'Nenhum programa disponível.',
        ];

      case 'es':
        return [
          'FECHAS',
          'PROGRAMAS DISPONIBLES',
          'Hoy',
          'Ayer',
          'No hay programas disponibles.',
        ];

      case 'fr':
        return [
          'DATES',
          'PROGRAMMES DISPONIBLES',
          'Aujourd’hui',
          'Hier',
          'Aucun programme disponible.',
        ];

      case 'de':
        return [
          'DATUM',
          'VERFÜGBARE SENDUNGEN',
          'Heute',
          'Gestern',
          'Keine Sendungen verfügbar.',
        ];

      case 'it':
        return [
          'DATE',
          'PROGRAMMI DISPONIBILI',
          'Oggi',
          'Ieri',
          'Nessun programma disponibile.',
        ];

      case 'nl':
        return [
          'DATUMS',
          'BESCHIKBARE PROGRAMMA’S',
          'Vandaag',
          'Gisteren',
          'Geen programma’s beschikbaar.',
        ];

      default:
        return [
          'DATES',
          'AVAILABLE PROGRAMMES',
          'Today',
          'Yesterday',
          'No programmes available.',
        ];
    }
  }

  String _dateLabel(
    DateTime date,
    List<String> labels,
  ) {
    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    final yesterday = DateTime(
      now.year,
      now.month,
      now.day - 1,
    );

    if (date == today) return labels[2];
    if (date == yesterday) return labels[3];

    return DateFormat('dd/MM/yyyy').format(date);
  }

  String _time(DateTime value) {
    return DateFormat('HH:mm').format(
      value.toLocal(),
    );
  }

  void _selectDate(DateTime date) {
    if (_leaving) return;

    setState(() {
      _selectedDate = date;
    });

    if (_programmeScroll.hasClients) {
      _programmeScroll.jumpTo(0);
    }
  }

  void _selectProgramme(EpgProgramme programme) {
    if (!mounted ||
        _leaving ||
        !_authorized) {
      return;
    }

    if (!_service.isAvailable(
      programme: programme,
      days: _service.archiveDays(widget.channel),
    )) {
      return;
    }

    _leaving = true;

    // Return the selected programme to Dashboard.
    // Playback is managed by the parent page.
    Navigator.of(context).pop<EpgProgramme>(
      programme,
    );
  }

  void _back() {
    if (!mounted || _leaving) return;

    _leaving = true;
    Navigator.of(context).pop();
  }

  static ButtonStyle _buttonStyle({
    bool selected = false,
  }) {
    return ButtonStyle(
      alignment: Alignment.centerLeft,

      foregroundColor:
          WidgetStateProperty.resolveWith<Color>(
        (states) {
          if (states.contains(WidgetState.focused)) {
            return Colors.black;
          }

          return selected ? gold : Colors.white;
        },
      ),

      backgroundColor:
          WidgetStateProperty.resolveWith<Color>(
        (states) {
          if (states.contains(WidgetState.focused)) {
            return gold;
          }

          return selected
              ? const Color(0xFF665522)
              : const Color(0xFF252525);
        },
      ),

      side:
          WidgetStateProperty.resolveWith<BorderSide>(
        (states) {
          final focused =
              states.contains(WidgetState.focused);

          return BorderSide(
            color: focused
                ? Colors.white
                : const Color(0xFF665522),
            width: focused ? 2 : 1,
          );
        },
      ),

      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _generation++;

    _dateScroll.dispose();
    _programmeScroll.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    final labels = _labels(
      Localizations.localeOf(context),
    );

    final dates = _groups.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    final programmes =
        _groups[_selectedDate] ??
        const <EpgProgramme>[];

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(
          LogicalKeyboardKey.escape,
          includeRepeats: false,
        ): _back,

        const SingleActivator(
          LogicalKeyboardKey.goBack,
          includeRepeats: false,
        ): _back,
      },

      child: Shortcuts(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(
            LogicalKeyboardKey.select,
          ): ActivateIntent(),

          SingleActivator(
            LogicalKeyboardKey.enter,
          ): ActivateIntent(),

          SingleActivator(
            LogicalKeyboardKey.numpadEnter,
          ): ActivateIntent(),

          SingleActivator(
            LogicalKeyboardKey.gameButtonA,
          ): ActivateIntent(),
        },

        child: Scaffold(
          backgroundColor: background,

          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(10),

              child: FocusTraversalGroup(
                child: Column(
                  children: [
                    Row(
                      children: [
                        TextButton.icon(
                          autofocus: true,
                          style: _buttonStyle(),
                          onPressed: _back,

                          icon: const Icon(
                            Icons.arrow_back,
                          ),

                          label: Text(
                            l.back.toUpperCase(),
                          ),
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Text(
                            'CATCH UP — $_channelName',

                            maxLines: 1,
                            overflow:
                                TextOverflow.ellipsis,

                            style: const TextStyle(
                              color: gold,
                              fontSize: 19,
                              fontWeight:
                                  FontWeight.bold,
                            ),
                          ),
                        ),

                        IconButton(
                          tooltip: l.reload,
                          style: _buttonStyle(),

                          onPressed:
                              _loading ? null : _load,

                          icon: const Icon(
                            Icons.refresh,
                          ),
                        ),
                      ],
                    ),

                    const Divider(
                      color: Color(0xFF665522),
                    ),

                    Expanded(
                      child: _loading
                          ? const Center(
                              child:
                                  CircularProgressIndicator(
                                color: gold,
                              ),
                            )
                          : dates.isEmpty
                              ? Center(
                                  child: Column(
                                    mainAxisSize:
                                        MainAxisSize.min,

                                    children: [
                                      const Icon(
                                        Icons.history,
                                        color: gold,
                                        size: 42,
                                      ),

                                      const SizedBox(
                                        height: 12,
                                      ),

                                      Text(
                                        labels[4],
                                        textAlign:
                                            TextAlign.center,
                                      ),

                                      const SizedBox(
                                        height: 12,
                                      ),

                                      TextButton(
                                        style:
                                            _buttonStyle(),
                                        onPressed: _load,
                                        child: Text(
                                          l.retry,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : LayoutBuilder(
                                  builder:
                                      (context, constraints) {
                                    final dateWidth =
                                        (constraints.maxWidth *
                                                0.28)
                                            .clamp(
                                              100.0,
                                              230.0,
                                            )
                                            .toDouble();

                                    return Row(
                                      children: [
                                        SizedBox(
                                          width: dateWidth,

                                          child: ColoredBox(
                                            color: panel,

                                            child: Column(
                                              children: [
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.all(
                                                    10,
                                                  ),

                                                  child: Text(
                                                    labels[0],

                                                    style:
                                                        const TextStyle(
                                                      color: gold,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),

                                                Expanded(
                                                  child:
                                                      Scrollbar(
                                                    controller:
                                                        _dateScroll,

                                                    thumbVisibility:
                                                        true,

                                                    child:
                                                        ListView.builder(
                                                      controller:
                                                          _dateScroll,

                                                      itemCount:
                                                          dates.length,

                                                      itemBuilder:
                                                          (context, index) {
                                                        final date =
                                                            dates[index];

                                                        return Padding(
                                                          padding:
                                                              const EdgeInsets.all(
                                                            4,
                                                          ),

                                                          child: TextButton(
                                                            style:
                                                                _buttonStyle(
                                                              selected:
                                                                  date ==
                                                                      _selectedDate,
                                                            ),

                                                            onPressed: () =>
                                                                _selectDate(
                                                              date,
                                                            ),

                                                            child: Text(
                                                              _dateLabel(
                                                                date,
                                                                labels,
                                                              ),
                                                            ),
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),

                                        const SizedBox(
                                          width: 10,
                                        ),

                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,

                                            children: [
                                              Padding(
                                                padding:
                                                    const EdgeInsets.all(
                                                  10,
                                                ),

                                                child: Text(
                                                  labels[1],

                                                  style:
                                                      const TextStyle(
                                                    color: gold,
                                                    fontWeight:
                                                        FontWeight.bold,
                                                  ),
                                                ),
                                              ),

                                              Expanded(
                                                child:
                                                    Scrollbar(
                                                  controller:
                                                      _programmeScroll,

                                                  thumbVisibility:
                                                      true,

                                                  child:
                                                      ListView.builder(
                                                    controller:
                                                        _programmeScroll,

                                                    itemCount:
                                                        programmes.length,

                                                    itemBuilder:
                                                        (context, index) {
                                                      final programme =
                                                          programmes[index];

                                                      return Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                          bottom: 6,
                                                        ),

                                                        child: TextButton(
                                                          style:
                                                              _buttonStyle(),

                                                          onPressed: () =>
                                                              _selectProgramme(
                                                            programme,
                                                          ),

                                                          child: Padding(
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                              vertical: 10,
                                                            ),

                                                            child: Row(
                                                              children: [
                                                                Text(
                                                                  _time(
                                                                    programme.start,
                                                                  ),

                                                                  style:
                                                                      const TextStyle(
                                                                    fontWeight:
                                                                        FontWeight.bold,
                                                                  ),
                                                                ),

                                                                const SizedBox(
                                                                  width: 12,
                                                                ),

                                                                Expanded(
                                                                  child: Column(
                                                                    crossAxisAlignment:
                                                                        CrossAxisAlignment.start,

                                                                    children: [
                                                                      Text(
                                                                        programme.title,
                                                                        maxLines: 2,
                                                                        overflow:
                                                                            TextOverflow.ellipsis,

                                                                        style:
                                                                            const TextStyle(
                                                                          fontWeight:
                                                                              FontWeight.bold,
                                                                        ),
                                                                      ),

                                                                      const SizedBox(
                                                                        height: 4,
                                                                      ),

                                                                      Text(
                                                                        '${_time(programme.start)} — ${_time(programme.end)}',

                                                                        style:
                                                                            const TextStyle(
                                                                          fontSize: 12,
                                                                        ),
                                                                      ),
                                                                    ],
                                                                  ),
                                                                ),

                                                                const SizedBox(
                                                                  width: 8,
                                                                ),

                                                                const Icon(
                                                                  Icons.play_circle_outline,
                                                                  size: 26,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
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
