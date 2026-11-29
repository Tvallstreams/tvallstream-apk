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

Future<void> _abrirSerie(Map<String, dynamic> item) async { 
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Abrir série: ${item['name'] ?? item['title'] ?? ''}')),
    );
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
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                    ],
                  ),
