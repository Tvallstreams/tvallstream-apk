import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';
import 'main.dart';

class PlayerPage extends StatefulWidget {
  final Map<String, dynamic> account;
  final String initialAction;
  const PlayerPage({
    super.key,
    required this.account,
    this.initialAction = 'get_live_streams',
  });

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  VideoPlayerController? _videoController;
  final TextEditingController _searchController = TextEditingController();
  Timer? _osdTimer;

  late String tipoAtual;
  List<dynamic> categorias = [];
  String categoriaSelecionada = 'ALL';
  List<dynamic> itens = [];
  final Set<String> favoritosIds = {};
  String filtroBusca = '';
  bool mostrarBusca = false;

  bool carregandoLista = true;
  bool carregandoVideo = false;
  bool isFullScreen = false;
  bool showOsd = true;

  String? selectedId;
  String tituloAtual = '';
  String? erroVideo;
  String? erroLista;

  String get dnsUrl =>
      (widget.account['dns_url'] ?? '').toString().replaceAll(RegExp(r'/$'), '');
  String get username => (widget.account['username'] ?? '').toString();
  String get password => (widget.account['password'] ?? '').toString();

  bool get isCatalogMode =>
      tipoAtual == 'get_vod_streams' || tipoAtual == 'get_series';

  Map<String, String> get _headers => const {
        'User-Agent': 'IPTV Smarters Player',
        'Accept': 'application/json',
      };

  String _itemId(Map<String, dynamic> item) {
    return (item['stream_id'] ?? item['series_id'] ?? item['num'] ?? '')
        .toString();
  }

  String _itemPoster(Map<String, dynamic> item) {
    return (item['stream_icon'] ?? item['cover'] ?? '').toString();
  }

  List<dynamic> get itensFiltrados {
    return itens.where((raw) {
      final item = raw as Map<String, dynamic>;
      final id = _itemId(item);

      if (categoriaSelecionada == 'FAVORITES') {
        if (!favoritosIds.contains('$tipoAtual:$id')) return false;
      } else if (categoriaSelecionada != 'ALL' &&
          (item['category_id'] ?? '').toString() != categoriaSelecionada) {
        return false;
      }

      if (filtroBusca.isNotEmpty &&
          !(item['name'] ?? '')
              .toString()
              .toLowerCase()
              .contains(filtroBusca.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();
  }

  int get totalFavoritosSecao {
    return favoritosIds.where((k) => k.startsWith('$tipoAtual:')).length;
  }

  String get nomeCategoriaAtual {
    if (categoriaSelecionada == 'FAVORITES') return 'Favorites';
    if (categoriaSelecionada == 'ALL') return 'Todos os Títulos';
    for (final c in categorias) {
      final map = c as Map<String, dynamic>;
      if ((map['category_id'] ?? '').toString() == categoriaSelecionada) {
        return (map['category_name'] ?? 'Categoria').toString();
      }
    }
    return 'Catálogo';
  }

  @override
  void initState() {
    super.initState();
    tipoAtual = widget.initialAction;
    _carregarSecao(tipoAtual);
  }

  @override
  void dispose() {
    _osdTimer?.cancel();
    _searchController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  void _toggleFavorito(Map<String, dynamic> item) {
    final key = '$tipoAtual:${_itemId(item)}';
    setState(() {
      if (favoritosIds.contains(key)) {
        favoritosIds.remove(key);
      } else {
        favoritosIds.add(key);
      }
    });
  }

  void _triggerOsd() {
    setState(() => showOsd = true);
    _osdTimer?.cancel();
    _osdTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && isFullScreen) setState(() => showOsd = false);
    });
  }

  void _entrarTelaCheia() {
    if (_videoController == null || !_videoController!.value.isInitialized) {
      return;
    }
    setState(() => isFullScreen = true);
    _triggerOsd();
  }

  Future<void> _sairTelaCheia() async {
    _osdTimer?.cancel();
    if (isCatalogMode) {
      final oldVideo = _videoController;
      _videoController = null;
      await oldVideo?.dispose();
      if (mounted) {
        setState(() {
          isFullScreen = false;
          showOsd = true;
          erroVideo = null;
        });
      }
    } else {
      setState(() {
        isFullScreen = false;
        showOsd = true;
      });
    }
  }

  String _categoryActionFor(String streamAction) {
    if (streamAction == 'get_vod_streams') return 'get_vod_categories';
    if (streamAction == 'get_series') return 'get_series_categories';
    return 'get_live_categories';
  }

  Future<void> _carregarSecao(String action) async {
    setState(() {
      tipoAtual = action;
      carregandoLista = true;
      erroLista = null;
      categorias = [];
      categoriaSelecionada = 'ALL';
      itens = [];
      filtroBusca = '';
      mostrarBusca = false;
      _searchController.clear();
    });

    try {
      final catAction = _categoryActionFor(action);
      final catUrl = Uri.parse(
        '$dnsUrl/player_api.php?username=${Uri.encodeComponent(username)}&password=${Uri.encodeComponent(password)}&action=$catAction',
      );
      final streamUrl = Uri.parse(
        '$dnsUrl/player_api.php?username=${Uri.encodeComponent(username)}&password=${Uri.encodeComponent(password)}&action=$action',
      );

      final results = await Future.wait([
        http.get(catUrl, headers: _headers),
        http.get(streamUrl, headers: _headers),
      ]);
      if (results.first.statusCode == 200) {
        final decodedCats = jsonDecode(results.first.body);
        if (decodedCats is List) {
          categorias = decodedCats;
          if (isCatalogMode && categorias.isNotEmpty) {
            final firstCat = categorias.first as Map<String, dynamic>;
            categoriaSelecionada =
                (firstCat['category_id'] ?? 'ALL').toString();
          }
        }
      }
      if (results.last.statusCode == 200) {
        final decoded = jsonDecode(results.last.body);
        if (decoded is List) {
          setState(() => itens = decoded);
        } else {
          setState(() => erroLista = 'Resposta inesperada do servidor');
        }
      } else {
        setState(
          () => erroLista =
              'Erro HTTP ${results.last.statusCode} ao buscar lista',
        );
      }
    } catch (e) {
      setState(() => erroLista = 'Erro de rede: $e');
    } finally {
      if (mounted) setState(() => carregandoLista = false);
    }
  }
  Future<void> _abrirDetalhesItem(Map<String, dynamic> item) async {
    if (tipoAtual == 'get_series') {
      await _abrirSerie(item);
      return;
    }

    final id = _itemId(item);
    final nome = (item['name'] ?? 'Título').toString();
    final poster = _itemPoster(item);
    final ext = (item['container_extension'] ?? 'mp4').toString();
    final rating = (item['rating'] ?? '').toString();
    final year = (item['year'] ?? item['releaseDate'] ?? '').toString();
    final plot = (item['plot'] ?? '').toString();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final isFav = favoritosIds.contains('$tipoAtual:$id');
          return Dialog(
            backgroundColor: const Color(0xFF0F1629),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: const Color(0xFF00D2FF).withValues(alpha: 0.35),
              ),
            ),
            child: Container(
              width: 680,
              padding: const EdgeInsets.all(24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 190,
                      height: 280,
                      color: const Color(0xFF172038),
                      child: poster.isNotEmpty
                          ? Image.network(
                              poster,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.movie_rounded,
                                size: 54,
                                color: Colors.white24,
                              ),
                            )
                          : const Icon(
                              Icons.movie_rounded,
                              size: 54,
                              color: Colors.white24,
                            ),
                    ),
                  ),
                  const SizedBox(width: 22),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                nome,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.close_rounded,
                                color: Colors.white60,
                              ),
                              onPressed: () => Navigator.pop(ctx),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          children: [
                            if (year.isNotEmpty)
                              _buildMetaBadge(Icons.calendar_today, year),
                            if (rating.isNotEmpty && rating != '0')
                              _buildMetaBadge(
                                Icons.star_rounded,
                                rating,
                                iconColor: Colors.amber,
                              ),
                            _buildMetaBadge(
                              Icons.high_quality_rounded,
                              ext.toUpperCase(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 110,
                          child: SingleChildScrollView(
                            child: Text(
                              plot.isNotEmpty
                                  ? plot
                                  : 'Clique em Assistir para iniciar a reprodução em tela cheia.',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13.5,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            ElevatedButton.icon(
                              autofocus: true,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF00D2FF),
                                foregroundColor: const Color(0xFF06101E),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(Icons.play_arrow_rounded, size: 24),
                              label: const Text(
                                'ASSISTIR AGORA',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              onPressed: () {
                                Navigator.pop(ctx);
                                final streamUrl =
                                    '$dnsUrl/movie/$username/$password/$id.$ext';
                                _reproduzirUrl(
                                  id: id,
                                  nome: nome,
                                  streamUrl: streamUrl,
                                  openFullScreen: true,
                                );
                              },
                            ),
                            const SizedBox(width: 12),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor:
                                    isFav ? Colors.amber : Colors.white,
                                side: BorderSide(
                                  color: isFav ? Colors.amber : Colors.white24,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: Icon(
                                isFav
                                    ? Icons.star_rounded
                                    : Icons.star_border_rounded,
                              ),
                              label: Text(isFav ? 'Favorito' : 'Favoritar'),
                              onPressed: () {
                                _toggleFavorito(item);
                                setModalState(() {});
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMetaBadge(
    IconData icon,
    String text, {
    Color iconColor = const Color(0xFF00D2FF),
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF17213B),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: iconColor),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _abrirSerie(Map<String, dynamic> serie) async {
    final seriesId = (serie['series_id'] ?? '').toString();
    final nomeSerie = (serie['name'] ?? 'Série').toString();
    final poster = _itemPoster(serie);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final url = Uri.parse(
        '$dnsUrl/player_api.php?username=${Uri.encodeComponent(username)}&password=${Uri.encodeComponent(password)}&action=get_series_info&series_id=$seriesId',
      );
      final res = await http.get(url, headers: _headers);
      if (!mounted) return;
      Navigator.pop(context);
      if (res.statusCode != 200) return;

      final data = jsonDecode(res.body);
