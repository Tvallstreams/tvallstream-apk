import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'movie_info_service.dart';

class MovieDetailsPage extends StatefulWidget {
  final Map<String, dynamic> movie;
  final String dns;
  final String username;
  final String password;
  final bool Function() isAuthorized;
  final bool Function() isFavorite;
  final Future<void> Function() onToggleFavorite;
  final Future<void> Function(BuildContext context) onWatch;

  const MovieDetailsPage({
    super.key,
    required this.movie,
    required this.dns,
    required this.username,
    required this.password,
    required this.isAuthorized,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onWatch,
  });

  @override
  State<MovieDetailsPage> createState() => _MovieDetailsPageState();
}

class _MovieDetailsPageState extends State<MovieDetailsPage> {
  static const Color gold = Color(0xFFD4AF37);
  static const Color background = Color(0xFF101010);

  // Explicit TV navigation. The reading area is focusable but never plays video.
  final FocusNode _backFocus = FocusNode(debugLabel: 'Movie back');
  final FocusNode _watchFocus = FocusNode(debugLabel: 'Movie watch');
  final FocusNode _favoriteFocus = FocusNode(debugLabel: 'Movie favorite');
  final FocusNode _readingFocus = FocusNode(debugLabel: 'Movie information');
  final ScrollController _scroll = ScrollController();
  bool _lastActionWasFavorite = false;

  Map<String, dynamic> _info = {};
  Map<String, dynamic> _movieData = {};
  bool _loading = true;
  bool _busy = false;

  static const Map<String, List<String>> _translations = {
    'en': [
      'WATCH NOW', 'Back', 'Favorites', 'Synopsis', 'Director', 'Cast',
      'Movie', 'No synopsis available.', 'Please try again.', 'Rating', 'Added',
    ],
    'pt': [
      'VER AGORA', 'Voltar', 'Favoritos', 'Sinopse', 'Realizador', 'Elenco',
      'Filme', 'Sinopse indisponível.', 'Tente novamente.', 'Avaliação', 'Adicionado',
    ],
    'es': [
      'VER AHORA', 'Volver', 'Favoritos', 'Sinopsis', 'Director', 'Reparto',
      'Película', 'Sinopsis no disponible.', 'Inténtalo de nuevo.', 'Valoración', 'Añadido',
    ],
    'fr': [
      'REGARDER', 'Retour', 'Favoris', 'Synopsis', 'Réalisateur', 'Distribution',
      'Film', 'Synopsis indisponible.', 'Réessayez.', 'Note', 'Ajouté',
    ],
    'de': [
      'JETZT ANSEHEN', 'Zurück', 'Favoriten', 'Handlung', 'Regie', 'Besetzung',
      'Film', 'Keine Beschreibung verfügbar.', 'Bitte erneut versuchen.', 'Bewertung', 'Hinzugefügt',
    ],
    'it': [
      'GUARDA ORA', 'Indietro', 'Preferiti', 'Trama', 'Regista', 'Cast',
      'Film', 'Trama non disponibile.', 'Riprova.', 'Valutazione', 'Aggiunto',
    ],
    'nl': [
      'NU KIJKEN', 'Terug', 'Favorieten', 'Synopsis', 'Regisseur', 'Cast',
      'Film', 'Geen synopsis beschikbaar.', 'Probeer opnieuw.', 'Beoordeling', 'Toegevoegd',
    ],
  };

  String _tr(int index) {
    final language = Localizations.localeOf(context).languageCode;
    return (_translations[language] ?? _translations['en']!)[index];
  }

  @override
  void initState() {
    super.initState();
    _loadMovieInfo();
  }

  @override
  void dispose() {
    _backFocus.dispose();
    _watchFocus.dispose();
    _favoriteFocus.dispose();
    _readingFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _text(dynamic value) {
    if (value == null) return '';
    if (value is String || value is num) {
      final result = value.toString().trim();
      if (result.toLowerCase() == 'null') return '';
      return result;
    }
    if (value is List) {
      return value
          .where((item) => item is String || item is num)
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .join(', ');
    }
    return '';
  }

  String _first(List<dynamic> values) {
    for (final value in values) {
      final result = _text(value);
      if (result.isNotEmpty) return result;
    }
    return '';
  }

  String _imageUrl(dynamic value) {
    if (value is List) {
      for (final entry in value) {
        final url = _imageUrl(entry);
        if (url.isNotEmpty) return url;
      }
      return '';
    }
    final url = _text(value);
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return '';
    }
    return url;
  }

  String _firstImage(List<dynamic> values) {
    for (final value in values) {
      final url = _imageUrl(value);
      if (url.isNotEmpty) return url;
    }
    return '';
  }

  Future<void> _loadMovieInfo() async {
    try {
      if (!widget.isAuthorized()) return;
      final movieId = _first([
        widget.movie['stream_id'],
        widget.movie['id'],
      ]);
      if (movieId.isEmpty) return;

      final result = await const MovieInfoService().getMovieInfo(
        dns: widget.dns,
        username: widget.username,
        password: widget.password,
        movieId: movieId,
      );
      if (!mounted || !widget.isAuthorized()) return;

      final info = result['info'];
      final movieData = result['movie_data'];
      setState(() {
        _info = info is Map ? Map<String, dynamic>.from(info) : {};
        _movieData = movieData is Map ? Map<String, dynamic>.from(movieData) : {};
      });
    } catch (_) {
      // Preserve catalog information without exposing credentials.
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  String get _title => _first([
        _info['name'], _info['title'], _movieData['name'],
        widget.movie['name'], widget.movie['title'], _tr(6),
      ]);

  String get _poster => _firstImage([
        _info['movie_image'], _info['cover_big'], _info['cover'],
        _movieData['stream_icon'], widget.movie['stream_icon'], widget.movie['cover'],
      ]);

  String get _backdrop => _firstImage([
        _info['backdrop_path'], _info['backdrop'], _info['background'],
      ]);

  String get _plot => _first([
        _info['plot'], _info['description'], _movieData['plot'],
        widget.movie['plot'], widget.movie['description'],
      ]);

  String get _year {
    final value = _first([
      _info['year'], _info['release_date'], _info['releasedate'], widget.movie['year'],
    ]);
    return RegExp(r'\b(19|20)\d{2}\b').firstMatch(value)?.group(0) ?? '';
  }

  String get _genre => _first([
        _info['genre'], _info['genres'], widget.movie['genre'],
      ]);

  String get _duration => _first([
        _info['duration'], widget.movie['duration'],
      ]);

  String get _rating => _first([
        _info['rating'], widget.movie['rating'],
        _info['rating_5based'], widget.movie['rating_5based'],
      ]);

  String get _director => _first([
        _info['director'], widget.movie['director'],
      ]);

  String get _added {
    final value = _first([_movieData['added'], widget.movie['added']]);
    if (value.isEmpty) return '';
    DateTime? date;
    final timestamp = int.tryParse(value);
    if (timestamp != null) {
      try {
        final milliseconds = timestamp > 9999999999 ? timestamp : timestamp * 1000;
        date = DateTime.fromMillisecondsSinceEpoch(milliseconds);
      } catch (_) {
        return '';
      }
    } else {
      date = DateTime.tryParse(value);
    }
    if (date == null) return '';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  List<Map<String, String>> get _cast {
    final value = _info['cast'] ?? _info['actors'] ?? widget.movie['cast'];
    final List<Map<String, String>> people = [];
    if (value is String) {
      for (final name in value.split(',')) {
        final actor = name.trim();
        if (actor.isNotEmpty) people.add({'name': actor, 'image': ''});
      }
    } else if (value is List) {
      for (final actor in value) {
        if (actor is String) {
          final name = actor.trim();
          if (name.isNotEmpty) people.add({'name': name, 'image': ''});
        } else if (actor is Map) {
          final name = _first([actor['name'], actor['actor']]);
          if (name.isNotEmpty) {
            people.add({
              'name': name,
              'image': _firstImage([
                actor['profile_url'], actor['profile_path'], actor['image'], actor['photo'],
              ]),
            });
          }
        }
      }
    }
    return people.take(20).toList();
  }

  bool get _routeCurrent =>
      mounted && ModalRoute.of(context)?.isCurrent == true;

  bool get _actionsEnabled => !_busy && widget.isAuthorized();

  void _scrollBy(double direction) {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final position = _scroll.position;
    final step = (position.viewportDimension * 0.48).clamp(70.0, 360.0);
    final target = (position.pixels + direction * step)
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if ((target - position.pixels).abs() > 0.5) {
      _scroll.jumpTo(target);
    }
  }

  void _focusBack() {
    if (_scroll.hasClients) {
      _scroll.jumpTo(_scroll.position.minScrollExtent);
    }
    _backFocus.requestFocus();
  }

  void _focusAction({required bool favorite}) {
    if (!_routeCurrent || !_actionsEnabled) {
      if (_routeCurrent) _focusBack();
      return;
    }
    _lastActionWasFavorite = favorite;
    final node = favorite ? _favoriteFocus : _watchFocus;
    node.requestFocus();
    final buttonContext = node.context;
    if (buttonContext != null && buttonContext.mounted) {
      Scrollable.ensureVisible(
        buttonContext,
        duration: Duration.zero,
        alignment: 0.35,
      );
    }
  }

  void _enterReading() {
    if (_favoriteFocus.hasPrimaryFocus) {
      _lastActionWasFavorite = true;
    } else if (_watchFocus.hasPrimaryFocus) {
      _lastActionWasFavorite = false;
    }
    _readingFocus.requestFocus();
    _scrollBy(1);
  }

  void _back() {
    if (_routeCurrent) Navigator.of(context).maybePop();
  }

  KeyEventResult _handleRemote(FocusNode node, KeyEvent event) {
    if (!_routeCurrent) return KeyEventResult.ignored;

    final key = event.logicalKey;
    final down = event is KeyDownEvent;
    final repeat = event is KeyRepeatEvent;
    final activate = key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA;

    if (key == LogicalKeyboardKey.goBack ||
        key == LogicalKeyboardKey.escape) {
      if (down) _back();
      return KeyEventResult.handled;
    }

    if (activate) {
      // Only an intentional press on one of the real buttons may activate it.
      // Reading and held OK must not start playback by accident.
      if (_readingFocus.hasPrimaryFocus || repeat) {
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    final up = key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.pageUp;
    final next = key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.pageDown;
    final left = key == LogicalKeyboardKey.arrowLeft;
    final right = key == LogicalKeyboardKey.arrowRight;
    if (!up && !next && !left && !right) {
      return KeyEventResult.ignored;
    }
    if (!down && !repeat) return KeyEventResult.handled;

    if (left || right) {
      if (_watchFocus.hasPrimaryFocus ||
          _favoriteFocus.hasPrimaryFocus ||
          _readingFocus.hasPrimaryFocus) {
        _focusAction(favorite: right);
      }
      return KeyEventResult.handled;
    }

    if (next) {
      if (_backFocus.hasPrimaryFocus && _actionsEnabled) {
        _focusAction(favorite: _lastActionWasFavorite);
      } else if (_readingFocus.hasPrimaryFocus) {
        _scrollBy(1);
      } else {
        _enterReading();
      }
      return KeyEventResult.handled;
    }

    if (_readingFocus.hasPrimaryFocus) {
      final hasScrolled = _scroll.hasClients &&
          _scroll.offset > _scroll.position.minScrollExtent + 1;
      if (hasScrolled) {
        _scrollBy(-1);
      } else {
        _focusAction(favorite: _lastActionWasFavorite);
      }
    } else if (!_backFocus.hasPrimaryFocus) {
      _focusBack();
    }
    return KeyEventResult.handled;
  }

  void _restoreActionFocus({required bool favorite}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_routeCurrent && _actionsEnabled) {
        _focusAction(favorite: favorite);
      }
    });
  }

  Future<void> _watchMovie() async {
    if (_busy || !widget.isAuthorized() || !_routeCurrent) return;
    setState(() => _busy = true);
    try {
      await widget.onWatch(context);
    } catch (_) {
      if (mounted) _showError();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _restoreActionFocus(favorite: false);
      }
    }
  }

  Future<void> _toggleFavorite() async {
    if (_busy || !widget.isAuthorized() || !_routeCurrent) return;
    setState(() => _busy = true);
    try {
      await widget.onToggleFavorite();
    } catch (_) {
      if (mounted) _showError();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _restoreActionFocus(favorite: true);
      }
    }
  }

  void _showError() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_tr(8)),
        backgroundColor: const Color(0xFF262626),
      ),
    );
  }

  Widget _placeholder() => const ColoredBox(
        color: Color(0xFF202020),
        child: Center(
          child: Icon(Icons.movie_outlined, color: gold, size: 52),
        ),
      );

  Widget _posterWidget(double width) {
    final poster = _poster;
    return Container(
      width: width,
      height: width * 1.5,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: gold.withOpacity(0.45)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.55),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: poster.isEmpty
            ? _placeholder()
            : Image.network(
                poster,
                fit: BoxFit.cover,
                cacheWidth: 360,
                errorBuilder: (_, __, ___) => _placeholder(),
              ),
      ),
    );
  }

  Widget _metadataChip(String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.07),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.white24),
        ),
        child: Text(
          value,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
      );

  Widget _actions() {
    final favorite = widget.isFavorite();
    final enabled = _actionsEnabled;
    return Wrap(
      spacing: 14,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ElevatedButton.icon(
          focusNode: _watchFocus,
          autofocus: true,
          onPressed: enabled ? _watchMovie : null,
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(
            _tr(0),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 0.6,
            ),
          ),
          style: ButtonStyle(
            minimumSize: MaterialStateProperty.all(const Size(190, 52)),
            backgroundColor: MaterialStateProperty.resolveWith((states) {
              if (states.contains(MaterialState.disabled)) return Colors.white12;
              if (states.contains(MaterialState.focused)) return const Color(0xFFFFE08A);
              return gold;
            }),
            foregroundColor: MaterialStateProperty.all(Colors.black),
            side: MaterialStateProperty.resolveWith(
              (states) => BorderSide(
                color: states.contains(MaterialState.focused)
                    ? Colors.white
                    : Colors.transparent,
                width: 2,
              ),
            ),
            shape: MaterialStateProperty.all(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ),
        Tooltip(
          message: _tr(2),
          child: OutlinedButton(
            focusNode: _favoriteFocus,
            onPressed: enabled ? _toggleFavorite : null,
            style: ButtonStyle(
              minimumSize: MaterialStateProperty.all(const Size(56, 52)),
              padding: MaterialStateProperty.all(const EdgeInsets.all(12)),
              foregroundColor: MaterialStateProperty.all(gold),
              backgroundColor: MaterialStateProperty.resolveWith(
                (states) => states.contains(MaterialState.focused)
                    ? const Color(0xFF55451C)
                    : Colors.black38,
              ),
              side: MaterialStateProperty.resolveWith(
                (states) => BorderSide(
                  color: states.contains(MaterialState.focused) ? Colors.white : gold,
                  width: 2,
                ),
              ),
              shape: MaterialStateProperty.all(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            child: Semantics(
              label: _tr(2),
              toggled: favorite,
              child: Icon(
                favorite ? Icons.star_rounded : Icons.star_border_rounded,
                size: 28,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _movieHeader() {
    final metadata = [
      if (_year.isNotEmpty) _year,
      if (_genre.isNotEmpty) _genre,
      if (_duration.isNotEmpty) _duration,
      if (_rating.isNotEmpty) '${_tr(9)}: $_rating',
      if (_added.isNotEmpty) '${_tr(10)}: $_added',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.bold,
            height: 1.15,
          ),
        ),
        if (metadata.isNotEmpty) ...[
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: metadata.map(_metadataChip).toList(),
          ),
        ],
        const SizedBox(height: 24),
        _actions(),
        if (_loading) ...[
          const SizedBox(height: 20),
          const SizedBox(
            width: 120,
            child: LinearProgressIndicator(color: gold, backgroundColor: Colors.white12),
          ),
        ],
        const SizedBox(height: 24),
        Text(
          _tr(3),
          style: const TextStyle(color: gold, fontSize: 20, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        Text(
          _plot.isEmpty ? _tr(7) : _plot,
          style: const TextStyle(fontSize: 17, height: 1.5, color: Colors.white70),
        ),
        if (_director.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            '${_tr(4)}: $_director',
            style: const TextStyle(color: Colors.white70, fontSize: 16),
          ),
        ],
      ],
    );
  }

  Widget _castSection() {
    final cast = _cast;
    if (cast.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _tr(5),
            style: const TextStyle(color: gold, fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 18,
            runSpacing: 20,
            children: cast.map((actor) {
              final image = actor['image'] ?? '';
              if (image.isEmpty) return _metadataChip(actor['name'] ?? '');
              return SizedBox(
                width: 100,
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 100,
                        height: 126,
                        child: Image.network(
                          image,
                          fit: BoxFit.cover,
                          cacheWidth: 120,
                          errorBuilder: (_, __, ___) => const ColoredBox(
                            color: Color(0xFF252525),
                            child: Icon(Icons.person_outline, color: gold, size: 42),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      actor['name'] ?? '',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _content() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 700;
        return Focus(
          focusNode: _readingFocus,
          skipTraversal: true,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Scrollbar(
                controller: _scroll,
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 36 : 20,
                    vertical: 24,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1200),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (wide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _posterWidget(230),
                                const SizedBox(width: 32),
                                Expanded(child: _movieHeader()),
                              ],
                            )
                          else ...[
                            Center(child: _posterWidget(180)),
                            const SizedBox(height: 28),
                            _movieHeader(),
                          ],
                          _castSection(),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // A focused reading area is visible even when the description fits.
              ListenableBuilder(
                listenable: _readingFocus,
                builder: (context, _) => IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: _readingFocus.hasPrimaryFocus
                            ? gold.withOpacity(0.7)
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final backdrop = _backdrop;
    // The key handler surrounds the entire route, including the Back button.
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.select, includeRepeats: false): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter, includeRepeats: false): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.gameButtonA, includeRepeats: false): ActivateIntent(),
      },
      child: Focus(
        canRequestFocus: false,
        onKeyEvent: _handleRemote,
        child: FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: Scaffold(
            backgroundColor: background,
            appBar: AppBar(
              backgroundColor: background,
              foregroundColor: gold,
              elevation: 0,
              leading: IconButton(
                focusNode: _backFocus,
                tooltip: _tr(1),
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: _back,
                style: ButtonStyle(
                  side: MaterialStateProperty.resolveWith(
                    (states) => BorderSide(
                      color: states.contains(MaterialState.focused)
                          ? gold
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
              ),
              title: const Text(
                'TVAllstream',
                style: TextStyle(
                  color: gold,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
            ),
            body: SafeArea(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (backdrop.isNotEmpty)
                    Image.network(
                      backdrop,
                      fit: BoxFit.cover,
                      cacheWidth: 800,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [
                          Color(0xAA101010),
                          Color(0xFF101010),
                          Color(0xFF101010),
                        ],
                      ),
                    ),
                  ),
                  _content(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
