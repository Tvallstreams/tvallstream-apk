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
      final info = (data is Map && data['info'] is Map)
          ? data['info'] as Map<String, dynamic>
          : <String, dynamic>{};
      final plot = (info['plot'] ?? serie['plot'] ?? '').toString();
      final episodesMap = (data is Map && data['episodes'] is Map)
          ? data['episodes'] as Map<String, dynamic>
          : <String, dynamic>{};
      if (episodesMap.isEmpty) return;

      final seasons = episodesMap.keys.toList();
      String selectedSeason = seasons.first;
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setModalState) {
            final epList = (episodesMap[selectedSeason] as List?) ?? [];
            return Dialog(
              backgroundColor: const Color(0xFF0F1629),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: const Color(0xFF00D2FF).withValues(alpha: 0.35),
                ),
              ),
              child: Container(
                width: 720,
                height: 440,
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (poster.isNotEmpty) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              poster,
                              width: 44,
                              height: 62,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                nomeSerie,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (plot.isNotEmpty)
                                Text(
                                  plot,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF17213B),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: selectedSeason,
                              dropdownColor: const Color(0xFF17213B),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                              items: seasons
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text('Temporada $s'),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setModalState(() => selectedSeason = val);
                                }
                              },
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
                    const Divider(color: Colors.white12, height: 22),
                    Expanded(
                      child: ListView.builder(
                        itemCount: epList.length,
                        itemBuilder: (_, idx) {
                          final ep = epList[idx] as Map<String, dynamic>;
                          final epNum =
                              (ep['episode_num'] ?? (idx + 1)).toString();
                          final epTitle =
                              (ep['title'] ?? 'Episódio $epNum').toString();
                          final epId = (ep['id'] ?? '').toString();
                          final ext =
                              (ep['container_extension'] ?? 'mp4').toString();
                          return ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            leading: CircleAvatar(
                              backgroundColor: const Color(0xFF00D2FF),
                              child: Text(
                                epNum,
                                style: const TextStyle(
                                  color: Color(0xFF06101E),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            title: Text(
                              epTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white),
                            ),
                            trailing: const Icon(
                              Icons.play_circle_fill_rounded,
                              color: Color(0xFF00D2FF),
                              size: 28,
                            ),
                            onTap: () {
                              Navigator.pop(ctx);
                              final streamUrl =
                                  '$dnsUrl/series/$username/$password/$epId.$ext';
                              _reproduzirUrl(
                                id: epId,
                                nome: '$nomeSerie - Ep. $epNum',
                                streamUrl: streamUrl,
                                openFullScreen: true,
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    } catch (_) {}
  }
  Future<void> _tocarItem(Map<String, dynamic> item) async {
    if (isCatalogMode) {
      await _abrirDetalhesItem(item);
      return;
    }
    final id = _itemId(item);
    final nome = (item['name'] ?? '').toString();
    if (selectedId == id &&
        _videoController != null &&
        _videoController!.value.isInitialized) {
      _entrarTelaCheia();
      return;
    }
    final streamUrl = '$dnsUrl/live/$username/$password/$id.m3u8';
    await _reproduzirUrl(id: id, nome: nome, streamUrl: streamUrl);
  }

  Future<void> _reproduzirUrl({
    required String id,
    required String nome,
    required String streamUrl,
    bool openFullScreen = false,
  }) async {
    setState(() {
      selectedId = id;
      tituloAtual = nome;
      carregandoVideo = true;
      erroVideo = null;
      if (openFullScreen) {
        isFullScreen = true;
        showOsd = true;
      }
    });
    final oldVideo = _videoController;
    _videoController = null;
    await oldVideo?.dispose();

    try {
      final vc = VideoPlayerController.networkUrl(
        Uri.parse(streamUrl),
        httpHeaders: const {'User-Agent': 'IPTV Smarters Player'},
      );
      await vc.initialize();
      await vc.play();
      if (!mounted) {
        await vc.dispose();
        return;
      }
      setState(() {
        _videoController = vc;
        carregandoVideo = false;
      });
      if (openFullScreen) _triggerOsd();
    } catch (e) {
      if (mounted) {
        setState(() {
          carregandoVideo = false;
          erroVideo = 'Erro ao abrir stream: $e';
        });
      }
    }
  }

  Widget _buildTabButton(String label, String action) {
    final active = tipoAtual == action;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: SizedBox(
          height: 36,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              padding: EdgeInsets.zero,
              backgroundColor:
                  active ? const Color(0xFF6352FF) : const Color(0xFF232742),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => _carregarSecao(action),
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopPillButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF00D2FF) : const Color(0xFF131D36),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: active
                ? const Color(0xFF00D2FF)
                : const Color(0xFF00D2FF).withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: active ? const Color(0xFF06101E) : const Color(0xFF00D2FF),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                color: active ? const Color(0xFF06101E) : Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildCatalogLayout(List<dynamic> lista) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A1124), Color(0xFF060B18)],
        ),
      ),
      child: SafeArea(
        child: Row(
          children: [
            Container(
              width: 280,
              decoration: BoxDecoration(
                color: const Color(0xFF0D162C),
                border: Border(
                  right: BorderSide(
                    color: const Color(0xFF00D2FF).withValues(alpha: 0.14),
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 16, 12),
                    child: Row(
                      children: [
                        const AppLogo(size: 28),
                        const SizedBox(width: 10),
                        const Text(
                          'CATEGORIES',
                          style: TextStyle(
                            color: Color(0xFF00D2FF),
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${categorias.length}',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () =>
                          setState(() => categoriaSelecionada = 'FAVORITES'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: categoriaSelecionada == 'FAVORITES'
                              ? const Color(0xFF00D2FF).withValues(alpha: 0.18)
                              : const Color(0xFF131E3A),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: categoriaSelecionada == 'FAVORITES'
                                ? const Color(0xFF00D2FF)
                                : Colors.amber.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: Colors.amber,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'Favorites',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.amber,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '$totalFavoritosSecao',
                                style: const TextStyle(
                                  color: Color(0xFF06101E),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Divider(color: Colors.white10, height: 1),
                  ),
                  Expanded(
                    child: carregandoLista
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: Color(0xFF00D2FF),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
                            itemCount: categorias.length + 1,
                            itemBuilder: (_, idx) {
                              final isAll = idx == 0;
                              final catId = isAll
                                  ? 'ALL'
                                  : ((categorias[idx - 1]
                                              as Map<String, dynamic>)[
                                          'category_id'] ??
                                      '')
                                      .toString();
                              final catName = isAll
                                  ? 'TODAS AS CATEGORIAS'
                                  : ((categorias[idx - 1]
                                              as Map<String, dynamic>)[
                                          'category_name'] ??
                                      '')
                                      .toString();
                              final selected = categoriaSelecionada == catId;

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () => setState(
                                    () => categoriaSelecionada = catId,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: selected
                                          ? const LinearGradient(
                                              colors: [
                                                Color(0xFF00B4DB),
                                                Color(0xFF0083B0),
                                              ],
                                            )
                                          : null,
                                      color:
                                          selected ? null : Colors.transparent,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      catName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: selected
                                            ? Colors.white
                                            : Colors.white70,
                                        fontWeight: selected
                                            ? FontWeight.w800
                                            : FontWeight.w500,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
                    child: Row(
                      children: [
                        _buildTopPillButton(
                          icon: Icons.home_rounded,
                          label: 'Home',
                          onTap: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: 10),
                        _buildTopPillButton(
                          icon: Icons.refresh_rounded,
                          label: 'Refresh',
                          onTap: () => _carregarSecao(tipoAtual),
                        ),
                        const SizedBox(width: 10),
                        _buildTopPillButton(
                          icon: Icons.search_rounded,
                          label: 'Search',
                          active: mostrarBusca || filtroBusca.isNotEmpty,
                          onTap: () {
                            setState(() {
                              mostrarBusca = !mostrarBusca;
                              if (!mostrarBusca) {
                                filtroBusca = '';
                                _searchController.clear();
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              '$nomeCategoriaAtual (${lista.length})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF00D2FF),
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (mostrarBusca)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
                      child: TextField(
                        controller: _searchController,
                        autofocus: true,
                        style: const TextStyle(color: Colors.white),
                        onChanged: (v) => setState(() => filtroBusca = v),
                        decoration: InputDecoration(
                          hintText: 'Pesquisar título nesta categoria...',
                          hintStyle: const TextStyle(color: Colors.white38),
                          prefixIcon: const Icon(
                            Icons.search,
                            color: Color(0xFF00D2FF),
                          ),
                          suffixIcon: filtroBusca.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.clear,
                                    color: Colors.white54,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => filtroBusca = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: const Color(0xFF131D36),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: const Color(0xFF00D2FF)
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: const Color(0xFF00D2FF)
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: carregandoLista
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: Color(0xFF00D2FF),
                            ),
                          )
                        : erroLista != null
                            ? Center(
                                child: Text(
                                  erroLista!,
                                  style:
                                      const TextStyle(color: Colors.redAccent),
                                ),
                              )
                            : lista.isEmpty
                                ? const Center(
                                    child: Text(
                                      'Nenhum título encontrado nesta categoria.',
                                      style: TextStyle(
                                        color: Colors.white54,
                                        fontSize: 15,
                                      ),
                                    ),
                                  )
                                : GridView.builder(
                                    padding: const EdgeInsets.fromLTRB(
                                      22,
                                      4,
                                      22,
                                      24,
                                    ),
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 4,
                                      childAspectRatio: 0.66,
                                      crossAxisSpacing: 16,
                                      mainAxisSpacing: 16,
                                    ),
                                    itemCount: lista.length,
                                    itemBuilder: (_, index) {
                                      final item =
                                          lista[index] as Map<String, dynamic>;
                                      final id = _itemId(item);
                                      final title =
                                          (item['name'] ?? '').toString();
                                      final poster = _itemPoster(item);
                                      final isFav = favoritosIds
                                          .contains('$tipoAtual:$id');
                                      return InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () => _abrirDetalhesItem(item),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF111A30),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: Border.all(
                                              color: const Color(0xFF00D2FF)
                                                  .withValues(alpha: 0.18),
                                            ),
                                          ),
                                          child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(13),
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                poster.isNotEmpty
                                                    ? Image.network(
                                                        poster,
                                                        fit: BoxFit.cover,
                                                        errorBuilder:
                                                            (_, __, ___) =>
                                                                Container(
                                                          color: const Color(
                                                            0xFF16213E,
                                                          ),
                                                          child: const Icon(
                                                            Icons.movie_rounded,
                                                            color:
                                                                Colors.white24,
                                                            size: 42,
                                                          ),
                                                        ),
                                                      )
                                                    : Container(
                                                        color: const Color(
                                                          0xFF16213E,
                                                        ),
                                                        child: const Icon(
                                                          Icons.movie_rounded,
                                                          color: Colors.white24,
                                                          size: 42,
                                                        ),
                                                      ),
                                                Positioned(
                                                  left: 0,
                                                  right: 0,
                                                  bottom: 0,
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.fromLTRB(
                                                      10,
                                                      26,
                                                      10,
                                                      10,
                                                    ),
                                                    decoration:
                                                        const BoxDecoration(
                                                      gradient: LinearGradient(
                                                        begin:
                                                            Alignment.topCenter,
                                                        end: Alignment
                                                            .bottomCenter,
                                                        colors: [
                                                          Colors.transparent,
                                                          Color(0xEE060B18),
                                                        ],
                                                      ),
                                                    ),
                                                    child: Text(
                                                      title,
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontSize: 12.5,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                Positioned(
                                                  top: 8,
                                                  right: 8,
                                                  child: InkWell(
                                                    onTap: () =>
                                                        _toggleFavorito(item),
                                                    child: Container(
                                                      padding:
                                                          const EdgeInsets.all(
                                                        6,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: Colors.black
                                                            .withValues(
                                                          alpha: 0.65,
                                                        ),
                                                        shape: BoxShape.circle,
                                                      ),
                                                      child: Icon(
                                                        isFav
                                                            ? Icons.star_rounded
                                                            : Icons
                                                                .star_border_rounded,
                                                        color: isFav
                                                            ? Colors.amber
                                                            : Colors.white70,
                                                        size: 19,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildVideoArea() {
    final vc = _videoController;
    return GestureDetector(
      onTap: () {
        if (isFullScreen) {
          _triggerOsd();
        } else if (vc != null && vc.value.isInitialized) {
          _entrarTelaCheia();
        }
      },
      child: Container(
        color: Colors.black,
        child: Stack(
          children: [
            Center(
              child: carregandoVideo
                  ? const CircularProgressIndicator(color: Color(0xFF00D2FF))
                  : erroVideo != null
                      ? Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                erroVideo!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.redAccent),
                              ),
                              if (isFullScreen) ...[
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  onPressed: _sairTelaCheia,
                                  icon: const Icon(Icons.arrow_back),
                                  label: const Text('Voltar ao Catálogo'),
                                ),
                              ],
                            ],
                          ),
                        )
                      : (vc != null && vc.value.isInitialized)
                          ? AspectRatio(
                              aspectRatio: vc.value.aspectRatio > 0
                                  ? vc.value.aspectRatio
                                  : 16 / 9,
                              child: VideoPlayer(vc),
                            )
                          : const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.ondemand_video_rounded,
                                  size: 54,
                                  color: Colors.white24,
                                ),
                                SizedBox(height: 10),
                                Text(
                                  'Selecione um título ao lado para iniciar',
                                  style: TextStyle(color: Colors.white54),
                                ),
                              ],
                            ),
            ),
            if (isFullScreen && showOsd && (vc == null || !vc.value.isInitialized))
              Positioned(
                top: 18,
                left: 18,
                child: SafeArea(
                  child: IconButton(
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                    onPressed: _sairTelaCheia,
                  ),
                ),
              ),
            if (vc != null &&
                vc.value.isInitialized &&
                (!isFullScreen || showOsd))
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  color: const Color(0xCC141726),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          vc.value.isPlaying ? Icons.pause : Icons.play_arrow,
                          color: Colors.white,
                        ),
                        onPressed: () {
                          setState(() => vc.value.isPlaying
                              ? vc.pause()
                              : vc.play());
                          if (isFullScreen) _triggerOsd();
                        },
                      ),
                      Expanded(
                        child: Text(
                          tituloAtual,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: isFullScreen
                            ? 'Sair da tela cheia'
                            : 'Tela cheia',
                        icon: Icon(
                          isFullScreen
                              ? Icons.fullscreen_exit
                              : Icons.fullscreen,
                          color: Colors.white,
                          size: 28,
                        ),
                        onPressed: () =>
                            isFullScreen ? _sairTelaCheia() : _entrarTelaCheia(),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final lista = itensFiltrados;
    return PopScope(
      canPop: !isFullScreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && isFullScreen) _sairTelaCheia();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0B0D17),
        body: isFullScreen
            ? _buildVideoArea()
            : isCatalogMode
                ? _buildCatalogLayout(lista)
                : Row(
                    children: [
                      Container(
                        width: 345,
                        color: const Color(0xFF121524),
                        padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  icon: const Icon(
                                    Icons.arrow_back_rounded,
                                    color: Colors.white70,
                                    size: 22,
                                  ),
                                  onPressed: () => Navigator.pop(context),
                                ),
                                const SizedBox(width: 8),
                                const AppLogo(size: 26),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'TvAllStream (${lista.length})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                _buildTabButton('Ao Vivo', 'get_live_streams'),
                                _buildTabButton('Filmes', 'get_vod_streams'),
                                _buildTabButton('Séries', 'get_series'),
                              ],
                            ),
                            const SizedBox(height: 6),
                            if (categorias.isNotEmpty)
                              Container(
                                height: 38,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1A1E33),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.white12),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    isExpanded: true,
                                    value: categoriaSelecionada,
                                    dropdownColor: const Color(0xFF1A1E33),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                    ),
                                    items: [
                                      const DropdownMenuItem(
                                        value: 'ALL',
                                        child: Text('Todas as Categorias'),
                                      ),
                                      ...categorias.map((c) {
                                        final map = c as Map<String, dynamic>;
                                        return DropdownMenuItem(
                                          value: (map['category_id'] ?? '')
                                              .toString(),
                                          child: Text(
                                            (map['category_name'] ?? '')
                                                .toString(),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        );
                                      }),
                                    ],
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(
                                          () => categoriaSelecionada = val,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: carregandoLista
                                  ? const Center(
                                      child: CircularProgressIndicator(),
                                    )
                                  : erroLista != null
                                      ? Center(
                                          child: Text(
                                            erroLista!,
                                            style: const TextStyle(
                                              color: Colors.redAccent,
                                            ),
                                          ),
                                        )
                                      : ListView.builder(
                                          itemCount: lista.length,
                                          itemBuilder: (_, idx) {
                                            final item = lista[idx]
                                                as Map<String, dynamic>;
                                            final id = _itemId(item);
                                            final selected = selectedId == id;
                                            return ListTile(
                                              dense: true,
                                              selected: selected,
                                              selectedTileColor:
                                                  const Color(0xFF232846),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              title: Text(
                                                (item['name'] ?? '').toString(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: selected
                                                      ? const Color(0xFF00D2FF)
                                                      : Colors.white,
                                                  fontWeight: selected
                                                      ? FontWeight.bold
                                                      : FontWeight.normal,
                                                ),
                                              ),
                                              onTap: () => _tocarItem(item),
                                            );
                                          },
                                        ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(child: _buildVideoArea()),
                    ],
                  ),
      ),
    );
  }
}
