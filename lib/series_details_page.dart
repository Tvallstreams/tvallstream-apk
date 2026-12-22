// TVAllstream Android - BUILD 254 TEST 03.
// Series details: one scrollable route, existing playback and PIN callbacks.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'player_page.dart';

enum _SeriesFocus { back, watch, favorite, reading, season, episode }

class SeriesDetailsPage extends StatefulWidget {
  final Map<String, dynamic> series;
  final String dns;
  final String username;
  final String password;
  final bool Function() isAuthorized;
  final bool Function() isFavorite;
  final Future<void> Function() onToggleFavorite;
  final Future<bool> Function(BuildContext) authorizeEpisode;

  const SeriesDetailsPage({
    super.key,
    required this.series,
    required this.dns,
    required this.username,
    required this.password,
    required this.isAuthorized,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.authorizeEpisode,
  });

  @override
  State<SeriesDetailsPage> createState() => _SeriesDetailsPageState();
}

class _SeriesDetailsPageState extends State<SeriesDetailsPage> {
  static const Color gold = Color(0xFFD4AF37);
  static const Color background = Color(0xFF101010);
  static const double _episodeHeight = 98;
  static const double _seasonWidth = 164;
  final _remote = FocusNode(debugLabel: 'Series details remote');
  final _scroll = ScrollController();
  final _seasonScroll = ScrollController();
  final _actionsKey = GlobalKey();
  final _seasonKey = GlobalKey();
  final _episodeKey = GlobalKey();
  _SeriesFocus _focus = _SeriesFocus.watch;
  _SeriesFocus _lastAction = _SeriesFocus.watch;
  Map<String, dynamic> _info = {};
  Map<String, List<Map<String, dynamic>>> _groups = {};
  List<String> _seasons = [];
  int _season = 0, _episode = 0;
  bool _loading = true, _loadFailed = false, _busy = false, _popping = false;
  DateTime _returnedAt = DateTime.fromMillisecondsSinceEpoch(0);

  // Same supported interface languages as the movie details screen.
  static const Map<String, List<String>> _translations = {
    'en': [
      'WATCH NOW', 'Back', 'Favorites', 'Synopsis', 'Director', 'Cast',
      'Series', 'No synopsis available.', 'Please try again.', 'Rating', 'Added',
      'Retry', 'Seasons', 'Season', 'Episodes', 'Episode', 'No episodes available.',
      'Unable to load episodes.',
    ],
    'pt': [
      'VER AGORA', 'Voltar', 'Favoritos', 'Sinopse', 'Realizador', 'Elenco',
      'Série', 'Sinopse indisponível.', 'Tente novamente.', 'Avaliação', 'Adicionado',
      'Tentar novamente', 'Temporadas', 'Temporada', 'Episódios', 'Episódio',
      'Não existem episódios disponíveis.', 'Não foi possível carregar os episódios.',
    ],
    'es': [
      'VER AHORA', 'Volver', 'Favoritos', 'Sinopsis', 'Director', 'Reparto',
      'Serie', 'Sinopsis no disponible.', 'Inténtalo de nuevo.', 'Valoración', 'Añadido',
      'Reintentar', 'Temporadas', 'Temporada', 'Episodios', 'Episodio',
      'No hay episodios disponibles.', 'No se pudieron cargar los episodios.',
    ],
    'fr': [
      'REGARDER', 'Retour', 'Favoris', 'Synopsis', 'Réalisateur', 'Distribution',
      'Série', 'Synopsis indisponible.', 'Réessayez.', 'Note', 'Ajouté',
      'Réessayer', 'Saisons', 'Saison', 'Épisodes', 'Épisode',
      'Aucun épisode disponible.', 'Impossible de charger les épisodes.',
    ],
    'de': [
      'JETZT ANSEHEN', 'Zurück', 'Favoriten', 'Handlung', 'Regie', 'Besetzung',
      'Serie', 'Keine Beschreibung verfügbar.', 'Bitte erneut versuchen.', 'Bewertung', 'Hinzugefügt',
      'Erneut versuchen', 'Staffeln', 'Staffel', 'Folgen', 'Folge',
      'Keine Folgen verfügbar.', 'Folgen konnten nicht geladen werden.',
    ],
    'it': [
      'GUARDA ORA', 'Indietro', 'Preferiti', 'Trama', 'Regista', 'Cast',
      'Serie', 'Trama non disponibile.', 'Riprova.', 'Valutazione', 'Aggiunto',
      'Riprova', 'Stagioni', 'Stagione', 'Episodi', 'Episodio',
      'Nessun episodio disponibile.', 'Impossibile caricare gli episodi.',
    ],
    'nl': [
      'NU KIJKEN', 'Terug', 'Favorieten', 'Synopsis', 'Regisseur', 'Cast',
      'Serie', 'Geen synopsis beschikbaar.', 'Probeer opnieuw.', 'Beoordeling', 'Toegevoegd',
      'Opnieuw proberen', 'Seizoenen', 'Seizoen', 'Afleveringen', 'Aflevering',
      'Geen afleveringen beschikbaar.', 'Afleveringen konden niet worden geladen.',
    ],
  };

  String _tr(int index) {
    final language = Localizations.localeOf(context).languageCode;
    return (_translations[language] ?? _translations['en']!)[index];
  }

  bool get _routeCurrent =>
      mounted && ModalRoute.of(context)?.isCurrent == true && !_popping;
  bool get _protectedBack => _busy ||
      DateTime.now().difference(_returnedAt).inMilliseconds < 700;
  List<Map<String, dynamic>> get _episodes => _seasons.isEmpty
      ? const <Map<String, dynamic>>[]
      : (_groups[_seasons[_season]] ?? const <Map<String, dynamic>>[]);

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_routeCurrent) _remote.requestFocus();
    });
  }

  @override
  void dispose() {
    _remote.dispose();
    _scroll.dispose();
    _seasonScroll.dispose();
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

  Map<String, dynamic> _map(dynamic value) {
    if (value is! Map) return {};
    return value.map<String, dynamic>((key, item) => MapEntry(key.toString(), item));
  }

  int _number(dynamic value) => int.tryParse(_text(value)) ?? 0;

  Future<void> _load() async {
    if (!widget.isAuthorized()) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final id = _first([widget.series['series_id'], widget.series['id']]);
      if (id.isEmpty) throw const FormatException('Missing series ID');
      final root = widget.dns.trim().replaceFirst(RegExp(r'/+$'), '');
      final uri = Uri.parse('$root/player_api.php').replace(queryParameters: {
        'username': widget.username,
        'password': widget.password,
        'action': 'get_series_info',
        'series_id': id,
      });
      final response = await http.get(uri, headers: {
        'User-Agent': 'Mozilla/5.0',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) throw const FormatException('Series request failed');
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw const FormatException('Invalid series response');
      final data = _map(decoded);
      if (!data.containsKey('episodes') && !data.containsKey('info')) {
        throw const FormatException('Missing series information');
      }
      final groups = <String, List<Map<String, dynamic>>>{};

      void add(dynamic raw, String fallbackSeason) {
        final ep = _map(raw);
        if (ep.isEmpty || _first([ep['id'], ep['episode_id']]).isEmpty) return;
        final season = _first([ep['season'], fallbackSeason, '1']);
        (groups[season] ??= <Map<String, dynamic>>[]).add({
          ...ep,
          'season': season,
        });
      }

      final rawEpisodes = data['episodes'];
      if (rawEpisodes is Map) {
        rawEpisodes.forEach((key, value) {
          if (value is List) {
            for (final ep in value) { add(ep, key.toString()); }
          } else if (value is Map) {
            for (final ep in value.values) { add(ep, key.toString()); }
          }
        });
      } else if (rawEpisodes is List) {
        for (final ep in rawEpisodes) { add(ep, '1'); }
      }
      final seasons = groups.keys.toList()..sort((a, b) {
        final result = _number(a).compareTo(_number(b));
        return result != 0 ? result : a.compareTo(b);
      });
      for (final season in seasons) {
        groups[season]!.sort((a, b) =>
            _number(a['episode_num']).compareTo(_number(b['episode_num'])));
      }
      if (!mounted || !widget.isAuthorized()) return;
      setState(() {
        _info = _map(data['info']);
        _groups = groups;
        _seasons = seasons;
        _season = 0;
        _episode = 0;
        _loadFailed = false;
      });
    } catch (_) {
      // Never print the provider URL or the credentials.
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _title => _first([
    _info['name'], _info['title'], widget.series['name'], widget.series['title'], _tr(6),
  ]);

  String get _poster => _firstImage([
    _info['cover'], _info['cover_big'], _info['movie_image'],
    widget.series['cover'], widget.series['stream_icon'],
  ]);

  String get _backdrop => _firstImage([
    _info['backdrop_path'], _info['backdrop'], _info['background'],
    widget.series['backdrop_path'], widget.series['backdrop'],
  ]);

  String get _plot => _first([
    _info['plot'], _info['description'], widget.series['plot'], widget.series['description'],
  ]);

  String get _year {
    final value = _first([
      _info['year'], _info['release_date'], _info['releaseDate'], _info['releasedate'],
      widget.series['year'], widget.series['releaseDate'], widget.series['release_date'],
    ]);
    return RegExp(r'\b(19|20)\d{2}\b').firstMatch(value)?.group(0) ?? '';
  }

  String get _genre => _first([_info['genre'], _info['genres'], widget.series['genre']]);
  String get _rating => _first([
    _info['rating'], widget.series['rating'], _info['rating_5based'], widget.series['rating_5based'],
  ]);
  String get _director => _first([_info['director'], widget.series['director']]);
  String get _duration {
    final value = _first([
      _info['episode_run_time'], widget.series['episode_run_time'],
    ]);
    final minutes = int.tryParse(value);
    if (minutes != null) return minutes > 0 ? '$minutes min' : '';
    return value;
  }

  String get _added {
    final value = _first([
      _info['added'], widget.series['added'],
    ]);
    if (value.isEmpty) return '';
    try {
      final timestamp = int.tryParse(value);
      final date = timestamp != null
          ? DateTime.fromMillisecondsSinceEpoch(timestamp > 9999999999 ? timestamp : timestamp * 1000)
          : DateTime.tryParse(value);
      if (date == null) return '';
      return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    } catch (_) { return ''; }
  }

  List<Map<String, String>> get _cast {
    final value = _info['cast'] ?? _info['actors'] ?? widget.series['cast'];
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

  Widget _placeholder() => const ColoredBox(
        color: Color(0xFF202020),
        child: Center(
          child: Icon(Icons.tv_rounded, color: gold, size: 52),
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

  // The remote operates a single focus controller, so directional focus never
  // gets stuck on a button while the text or episode list needs scrolling.
  double? _offsetFor(GlobalKey key) {
    final object = key.currentContext?.findRenderObject();
    if (object is! RenderBox || !object.attached || !object.hasSize) return null;
    final viewport = RenderAbstractViewport.maybeOf(object);
    if (viewport == null) return null;
    return viewport.getOffsetToReveal(object, 0).offset;
  }

  void _jump(double value) {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final p = _scroll.position;
    final next = value.clamp(p.minScrollExtent, p.maxScrollExtent).toDouble();
    if ((next - p.pixels).abs() > 0.5) _scroll.jumpTo(next);
  }

  void _reveal(double top, double height) {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final p = _scroll.position;
    if (top < p.pixels) {
      _jump(top);
    } else if (top + height > p.pixels + p.viewportDimension) {
      _jump(top + height - p.viewportDimension);
    }
  }

  void _revealActions() {
    final top = _offsetFor(_actionsKey);
    final object = _actionsKey.currentContext?.findRenderObject();
    if (top != null && object is RenderBox && object.hasSize) {
      _reveal(top, object.size.height);
    }
  }

  void _revealSeason() {
    final top = _offsetFor(_seasonKey);
    final object = _seasonKey.currentContext?.findRenderObject();
    if (top != null && object is RenderBox && object.hasSize) {
      _reveal(top, object.size.height);
    }
    if (!_seasonScroll.hasClients || !_seasonScroll.position.hasContentDimensions) return;
    final p = _seasonScroll.position;
    final start = _season * _seasonWidth;
    double target = p.pixels;
    if (start < p.pixels) {
      target = start;
    } else if (start + _seasonWidth > p.pixels + p.viewportDimension) {
      target = start + _seasonWidth - p.viewportDimension;
    }
    _seasonScroll.jumpTo(target.clamp(p.minScrollExtent, p.maxScrollExtent).toDouble());
  }

  void _revealEpisode() {
    final top = _offsetFor(_episodeKey);
    if (top != null && _episodes.isNotEmpty) {
      _reveal(top + 1 + _episode * _episodeHeight, _episodeHeight);
    }
  }

  void _afterLayout(void Function() callback, _SeriesFocus expected) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_routeCurrent && _focus == expected) callback();
    });
  }

  void _focusAction(_SeriesFocus action) {
    setState(() {
      _focus = action;
      _lastAction = action;
    });
    _afterLayout(_revealActions, action);
  }

  void _focusBack() {
    setState(() => _focus = _SeriesFocus.back);
    _jump(0);
  }

  void _focusSeason({int? index, bool alignTop = false}) {
    if (_seasons.isEmpty) return;
    setState(() {
      if (index != null && index != _season) {
        _season = index.clamp(0, _seasons.length - 1).toInt();
        _episode = 0;
      }
      _focus = _SeriesFocus.season;
    });
    _afterLayout(() {
      final top = _offsetFor(_seasonKey);
      if (alignTop && top != null) _jump(top);
      _revealSeason();
    }, _SeriesFocus.season);
  }

  void _focusEpisode(int index) {
    if (_episodes.isEmpty) return;
    setState(() {
      _episode = index.clamp(0, _episodes.length - 1).toInt();
      _focus = _SeriesFocus.episode;
    });
    _afterLayout(_revealEpisode, _SeriesFocus.episode);
  }

  void _readDown() {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final p = _scroll.position;
    final step = (p.viewportDimension * 0.48).clamp(70.0, 360.0);
    final seasonTop = _offsetFor(_seasonKey);
    // Once the season selector comes into view, the arrows select real buttons.
    if (_seasons.isNotEmpty && seasonTop != null &&
        (p.pixels + step + p.viewportDimension * 0.55 >= seasonTop ||
         p.pixels >= p.maxScrollExtent - 1)) {
      _focusSeason();
      return;
    }
    _jump(p.pixels + step);
  }

  void _readUp() {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) {
      _focusAction(_lastAction);
      return;
    }
    final p = _scroll.position;
    final actionTop = _offsetFor(_actionsKey) ?? 0;
    final threshold = actionTop > p.minScrollExtent ? actionTop : p.minScrollExtent;
    if (p.pixels <= threshold + 1) {
      _focusAction(_lastAction);
      return;
    }
    final step = (p.viewportDimension * 0.48).clamp(70.0, 360.0);
    _jump(p.pixels - step);
  }

  void _startReading() {
    setState(() => _focus = _SeriesFocus.reading);
    _readDown();
  }

  void _backToReading() {
    setState(() => _focus = _SeriesFocus.reading);
    if (_scroll.hasClients) {
      final top = _offsetFor(_seasonKey);
      final page = _scroll.position.viewportDimension;
      if (top != null) _jump(top - page * 0.85);
    }
  }

  void _watch() {
    if (!_routeCurrent || _busy || !widget.isAuthorized()) return;
    if (_loadFailed && !_loading) {
      setState(() {
        _loading = true;
        _loadFailed = false;
      });
      _load();
    } else if (_seasons.isNotEmpty) {
      // WATCH NOW moves to the episode selection on this same screen.
      // It never autoplays an episode or bypasses its authorization.
      _focusSeason(alignTop: true);
    }
  }

  Future<void> _favorite() async {
    if (!_routeCurrent || _busy || !widget.isAuthorized()) return;
    setState(() => _busy = true);
    try {
      await widget.onToggleFavorite();
    } catch (_) {
      if (mounted) _showError();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (_routeCurrent) {
          _remote.requestFocus();
          _focusAction(_SeriesFocus.favorite);
        }
      }
    }
  }

  Future<void> _play(int index) async {
    if (!_routeCurrent || _busy || !widget.isAuthorized() ||
        index < 0 || index >= _episodes.length) return;
    if (DateTime.now().difference(_returnedAt).inMilliseconds < 700) return;
    final episode = _episodes[index];
    setState(() {
      _focus = _SeriesFocus.episode;
      _episode = index;
      _busy = true;
    });
    try {
      // Same per-episode authorization/PIN check and PlayerPage as before.
      if (!await widget.authorizeEpisode(context) ||
          !_routeCurrent || !widget.isAuthorized()) return;
      final id = _first([episode['id'], episode['episode_id']]);
      if (id.isEmpty) return;
      final rawExtension = _first([episode['container_extension'], 'mkv']);
      final extension = RegExp(r'^[a-zA-Z0-9]+$').hasMatch(rawExtension)
          ? rawExtension : 'mkv';
      final root = widget.dns.trim().replaceFirst(RegExp(r'/+$'), '');
      final url = '$root/series/${Uri.encodeComponent(widget.username)}/'
          '${Uri.encodeComponent(widget.password)}/${Uri.encodeComponent(id)}.$extension';
      final season = _text(episode['season']);
      final epNumber = _first([episode['episode_num'], (index + 1).toString()]);
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlayerPage(
            title: '$_title - T$season E$epNumber',
            url: url,
            type: 'series',
            isAuthorized: widget.isAuthorized,
          ),
        ),
      );
    } catch (_) {
      if (mounted) _showError();
    } finally {
      _returnedAt = DateTime.now();
      if (mounted) {
        setState(() => _busy = false);
        if (_routeCurrent) {
          _remote.requestFocus();
          _afterLayout(_revealEpisode, _SeriesFocus.episode);
        }
      }
    }
  }

  void _showError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_tr(8)), backgroundColor: const Color(0xFF262626)),
    );
  }

  void _back() {
    if (!_routeCurrent || _protectedBack) return;
    _popping = true;
    Navigator.of(context).pop();
  }

  KeyEventResult _handleRemote(FocusNode node, KeyEvent event) {
    if (!_routeCurrent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final press = event is KeyDownEvent;
    final repeat = event is KeyRepeatEvent;
    final up = key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.pageUp;
    final down = key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.pageDown;
    final left = key == LogicalKeyboardKey.arrowLeft;
    final right = key == LogicalKeyboardKey.arrowRight;
    final ok = key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA;
    final back = key == LogicalKeyboardKey.goBack || key == LogicalKeyboardKey.escape;
    if (!up && !down && !left && !right && !ok && !back) return KeyEventResult.ignored;

    if (back) {
      if (press) _back();
      return KeyEventResult.handled;
    }
    if (_busy || !widget.isAuthorized() || (!press && !repeat)) {
      return KeyEventResult.handled;
    }

    if (ok) {
      if (!press) return KeyEventResult.handled;
      switch (_focus) {
        case _SeriesFocus.back:
          _back();
          break;
        case _SeriesFocus.watch:
          _watch();
          break;
        case _SeriesFocus.favorite:
          _favorite();
          break;
        case _SeriesFocus.episode:
          _play(_episode);
          break;
        case _SeriesFocus.season:
          _focusEpisode(0);
          break;
        case _SeriesFocus.reading:
          break;
      }
      return KeyEventResult.handled;
    }

    switch (_focus) {
      case _SeriesFocus.back:
        if (down) _focusAction(_lastAction);
        break;
      case _SeriesFocus.watch:
      case _SeriesFocus.favorite:
        if (left || right) {
          _focusAction(right ? _SeriesFocus.favorite : _SeriesFocus.watch);
        } else if (up) {
          _focusBack();
        } else if (down) {
          _startReading();
        }
        break;
      case _SeriesFocus.reading:
        if (up) {
          _readUp();
        } else if (down) {
          _readDown();
        } else if (left || right) {
          _focusAction(right ? _SeriesFocus.favorite : _SeriesFocus.watch);
        }
        break;
      case _SeriesFocus.season:
        if (left && _season > 0) {
          _focusSeason(index: _season - 1);
        } else if (right && _season + 1 < _seasons.length) {
          _focusSeason(index: _season + 1);
        } else if (up) {
          _backToReading();
        } else if (down) {
          _focusEpisode(0);
        }
        break;
      case _SeriesFocus.episode:
        if (up && _episode > 0) {
          _focusEpisode(_episode - 1);
        } else if (up) {
          _focusSeason();
        } else if (down && _episode + 1 < _episodes.length) {
          _focusEpisode(_episode + 1);
        } else if (left) {
          _focusSeason();
        }
        break;
    }
    return KeyEventResult.handled;
  }

  Widget _actionButton({
    required _SeriesFocus target,
    required VoidCallback onTap,
    required Widget child,
    required String label,
    bool primary = false,
    bool enabled = true,
  }) {
    final focused = _focus == target;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: focused,
      label: label,
      child: Material(
        color: primary
            ? (enabled ? (focused ? const Color(0xFFFFE08A) : gold) : Colors.white12)
            : (focused ? const Color(0xFF55451C) : Colors.black38),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          canRequestFocus: false,
          borderRadius: BorderRadius.circular(8),
          onTap: enabled ? () {
            _remote.requestFocus();
            _focusAction(target);
            onTap();
          } : null,
          child: Container(
            constraints: BoxConstraints(minWidth: primary ? 190 : 56, minHeight: 52),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: focused ? Colors.white : (primary ? Colors.transparent : gold),
                width: 2,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _actions() {
    final watchText = _loadFailed ? _tr(11) : _tr(0);
    final favorite = widget.isFavorite();
    final authorized = widget.isAuthorized() && !_busy;
    return Wrap(
      key: _actionsKey,
      spacing: 14,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _actionButton(
          target: _SeriesFocus.watch,
          primary: true,
          enabled: authorized && !_loading && (_loadFailed || _seasons.isNotEmpty),
          onTap: _watch,
          label: watchText,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(_loadFailed ? Icons.refresh : Icons.play_arrow_rounded, color: Colors.black),
              const SizedBox(width: 8),
              Text(watchText, style: const TextStyle(
                color: Colors.black, fontWeight: FontWeight.bold, letterSpacing: 0.6,
              )),
            ],
          ),
        ),
        _actionButton(
          target: _SeriesFocus.favorite,
          onTap: _favorite,
          enabled: authorized,
          label: _tr(2),
          child: Icon(favorite ? Icons.star_rounded : Icons.star_border_rounded,
              color: gold, size: 28),
        ),
      ],
    );
  }

  Widget _seriesHeader() {
    final metadata = [
      if (_year.isNotEmpty) _year,
      if (_genre.isNotEmpty) _genre,
      if (_duration.isNotEmpty) _duration,
      if (_rating.isNotEmpty) '${_tr(9)}: $_rating',
      if (_added.isNotEmpty) '${_tr(10)}: $_added',
      if (_seasons.isNotEmpty) '${_tr(12)}: ${_seasons.length}',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_title, style: const TextStyle(
          color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold, height: 1.15,
        )),
        if (metadata.isNotEmpty) ...[
          const SizedBox(height: 18),
          Wrap(spacing: 8, runSpacing: 8, children: metadata.map(_metadataChip).toList()),
        ],
        const SizedBox(height: 24),
        _actions(),
        if (_loading) ...[
          const SizedBox(height: 20),
          const SizedBox(width: 120, child: LinearProgressIndicator(
            color: gold, backgroundColor: Colors.white12,
          )),
        ],
        const SizedBox(height: 24),
        Text(_tr(3), style: const TextStyle(
          color: gold, fontSize: 20, fontWeight: FontWeight.w600,
        )),
        const SizedBox(height: 10),
        Text(_plot.isEmpty ? _tr(7) : _plot, style: const TextStyle(
          color: Colors.white70, fontSize: 17, height: 1.5,
        )),
        if (_director.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('${_tr(4)}: $_director', style: const TextStyle(
            color: Colors.white70, fontSize: 16,
          )),
        ],
      ],
    );
  }

  Widget _centered(Widget child, bool wide) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: wide ? 36 : 20),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }

  Widget _details(bool wide) {
    return _centered(
      Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _posterWidget(230),
                  const SizedBox(width: 32),
                  Expanded(child: _seriesHeader()),
                ],
              )
            else ...[
              Center(child: _posterWidget(180)),
              const SizedBox(height: 28),
              _seriesHeader(),
            ],
            _castSection(),
          ],
        ),
      ),
      wide,
    );
  }

  Widget _seasonButton(int index) {
    final active = index == _season;
    final focused = active && _focus == _SeriesFocus.season;
    return SizedBox(
      width: _seasonWidth,
      child: Padding(
        padding: const EdgeInsets.only(right: 10),
        child: Semantics(
          button: true,
          selected: active,
          child: Material(
            color: active ? (focused ? gold : const Color(0xFF55451C)) : Colors.black38,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              canRequestFocus: false,
              borderRadius: BorderRadius.circular(8),
              onTap: _busy || !widget.isAuthorized() ? null : () {
                _remote.requestFocus();
                _focusSeason(index: index);
              },
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: focused ? Colors.white : (active ? gold : Colors.white24),
                    width: focused ? 2 : 1,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text('${_tr(13)} ${_seasons[index]}',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: focused ? Colors.black : Colors.white,
                    fontWeight: active ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _seasonPanel(bool wide) {
    return _centered(
      Column(
        key: _seasonKey,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_tr(12), style: const TextStyle(
            color: gold, fontSize: 22, fontWeight: FontWeight.bold,
          )),
          const SizedBox(height: 12),
          if (_seasons.isNotEmpty)
            SingleChildScrollView(
              controller: _seasonScroll,
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(_seasons.length, _seasonButton),
              ),
            )
          else if (!_loading)
            Text(_loadFailed ? _tr(17) : _tr(16),
              style: const TextStyle(color: Colors.white70, fontSize: 16),
            ),
          if (_seasons.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('${_tr(14)} (${_episodes.length})', style: const TextStyle(
              color: gold, fontSize: 20, fontWeight: FontWeight.bold,
            )),
            const SizedBox(height: 10),
          ],
        ],
      ),
      wide,
    );
  }

  Widget _episodeTile(int index, bool wide) {
    final episode = _episodes[index];
    final info = _map(episode['info']);
    final number = _first([episode['episode_num'], (index + 1).toString()]);
    final name = _first([episode['title'], episode['name'], '${_tr(15)} $number']);
    final duration = _first([info['duration'], episode['duration']]);
    final image = _firstImage([info['movie_image'], info['cover'], episode['cover']]);
    final focused = _focus == _SeriesFocus.episode && _episode == index;
    return _centered(
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Semantics(
          button: true,
          selected: focused,
          label: '${_tr(15)} $number: $name',
          child: Material(
            color: focused ? const Color(0xFF3A3014) : const Color(0xEE1A1A1A),
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              canRequestFocus: false,
              borderRadius: BorderRadius.circular(8),
              onTap: _busy || !widget.isAuthorized() ? null : () {
                _remote.requestFocus();
                _focusEpisode(index);
                _play(index);
              },
              child: Container(
                height: _episodeHeight - 8,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: focused ? gold : Colors.white12,
                    width: focused ? 2 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    if (image.isNotEmpty && wide)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.network(image, width: 110, height: 64, fit: BoxFit.cover,
                          cacheWidth: 220, errorBuilder: (_, __, ___) => const SizedBox(
                            width: 110, height: 64,
                            child: Icon(Icons.tv_rounded, color: gold),
                          ),
                        ),
                      )
                    else
                      Container(
                        width: 45, height: 45,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: focused ? gold : Colors.white12,
                          shape: BoxShape.circle,
                        ),
                        child: Text(number, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: focused ? Colors.black : Colors.white,
                            fontWeight: FontWeight.bold),
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('E$number - $name',
                            maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: focused ? gold : Colors.white, fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (duration.isNotEmpty)
                            Text(duration, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.play_circle_outline, size: 28, color: gold),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      wide,
    );
  }

  Widget _content() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 700;
        return Stack(
          fit: StackFit.expand,
          children: [
            Scrollbar(
              controller: _scroll,
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  SliverToBoxAdapter(child: _details(wide)),
                  SliverToBoxAdapter(child: _seasonPanel(wide)),
                  SliverToBoxAdapter(child: SizedBox(key: _episodeKey, height: 1)),
                  // Only build visible episode rows, even for very long series.
                  SliverFixedExtentList(
                    itemExtent: _episodeHeight,
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _episodeTile(index, wide),
                      childCount: _episodes.length,
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
            if (_focus == _SeriesFocus.reading)
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: gold.withOpacity(0.7), width: 2),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final backdrop = _backdrop;
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (!didPop) _back();
      },
      child: Focus(
        focusNode: _remote,
        autofocus: true,
        descendantsAreFocusable: false,
        onKeyEvent: _handleRemote,
        child: Scaffold(
          backgroundColor: background,
          appBar: AppBar(
            backgroundColor: background,
            foregroundColor: gold,
            elevation: 0,
            leading: Padding(
              padding: const EdgeInsets.all(6),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _focus == _SeriesFocus.back ? gold : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: IconButton(
                  tooltip: _tr(1),
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: _back,
                ),
              ),
            ),
            title: const Text('TVAllstream', style: TextStyle(
              color: gold, fontWeight: FontWeight.bold, fontSize: 20,
            )),
          ),
          body: SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (backdrop.isNotEmpty)
                  Image.network(backdrop, fit: BoxFit.cover, cacheWidth: 800,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [Color(0xAA101010), Color(0xFF101010), Color(0xFF101010)],
                    ),
                  ),
                ),
                _content(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
