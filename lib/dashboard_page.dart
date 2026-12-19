// dashboard_page.dart - BUILD 266 WINDOWS GOLD (visual only)
import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'player_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'l10n/app_localizations.dart';
import 'welcome_page.dart';

class DashboardPage extends StatefulWidget {
  final String dnsUrl; final String username; final String password; final String expireDate; final String mac;
  final String initialSection;
  final bool fromHome;
  const DashboardPage({super.key, required this.mac, required this.dnsUrl, required this.username, required this.password, required this.expireDate, this.initialSection = 'live', this.fromHome = false});
  @override State<DashboardPage> createState()=> _DState();
}

class _DState extends State<DashboardPage> {
  String tab='live'; List allItems=[]; List categories=[]; String selCat='all'; bool loading=true;
  int page = 0;
  static const pageSize = 25;
  String query = '';
  final searchCtrl = TextEditingController();
  final categoryCtrl = ScrollController();
  final Set<String> favorites = {};
  String get favoriteStorage => 'favorites_v1_${Supabase.instance.client.auth.currentUser?.id}_${widget.mac}';
  String itemKey(dynamic item) => '$tab:${item['stream_id'] ?? item['series_id'] ?? item['id']}';
  Future<void> loadFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() => favorites.addAll(prefs.getStringList(favoriteStorage) ?? []));
    } catch (_) { /* Local preferences unavailable. */ }
  }
  Future<void> toggleFavorite(dynamic item) async {
    final key = itemKey(item);
    setState(() { if (!favorites.remove(key)) favorites.add(key); });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(favoriteStorage, favorites.toList());
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).error)));
    }
  }
  final ScrollController scrollCtrl=ScrollController();

  Map<String,String> get apiHeaders => {'User-Agent':'Mozilla/5.0','Accept':'application/json'};
  String get dnsPanel{ var d=widget.dnsUrl.trim(); if(d.endsWith('/')) d=d.substring(0,d.length-1); if(!d.startsWith('http')) d='https://$d'; return d; }
  String get dnsVideo => dnsPanel; String get dnsApi => dnsPanel;
  List<String> get tabNames=> ['live','vod','series'];

  String loadError = '';
  int _loadGeneration = 0;
  Timer? _licenseTimer;
  bool _checking = false;
  bool _leaving = false;
  bool _authorized = false;

  @override void initState(){
    super.initState();
    tab = tabNames.contains(widget.initialSection) ? widget.initialSection : 'live';
    loadFavorites();
    _start();
    _licenseTimer = Timer.periodic(const Duration(seconds: 60), (_) => _checkLicense());

  }
  Future<void> _start() async {
    await _checkLicense();
    if(mounted && _authorized && !_leaving) await _loadTab(tab);
  }
  Future<void> _checkLicense() async {
    if(_checking || _leaving || !mounted) return;
    _checking = true;
    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser?.id;
      if(uid == null) { _goBack(); return; }
      final row = await client.from('mac_users')
          .select('mac_address,dns_url,username,password,expire_date')
          .eq('auth_user_id', uid).maybeSingle()
          .timeout(const Duration(seconds: 15));
      if(!mounted || _leaving) return;
      if(row == null || row['mac_address'] != widget.mac ||
          row['dns_url'] != widget.dnsUrl || row['username'] != widget.username ||
          row['password'] != widget.password || row['expire_date'] != widget.expireDate) {
        _goBack();
        return;
      }
      _authorized = true;
    } catch (_) {
      if(mounted) _goBack();
    } finally { _checking = false; }
  }
  @override void dispose(){ _licenseTimer?.cancel(); scrollCtrl.dispose(); categoryCtrl.dispose(); searchCtrl.dispose(); super.dispose(); }

  Future<void> _loadTab(String t) async {
    if (!_authorized || _leaving || !mounted) return;
    final generation = ++_loadGeneration;
    bool active() => mounted && !_leaving && generation == _loadGeneration;
    String stage = 'categorias';
    void fail(String message) {
      if (!active()) return;
      setState(() { loading = false; loadError = message; });
    }
    setState(() {
      tab = t; loading = true;
      selCat = 'all'; page = 0; query = ''; searchCtrl.clear();
      allItems = []; categories = []; loadError = '';
    });
    try {
      String action = 'get_live_streams';
      String catAction = 'get_live_categories';
      if (t == 'vod') { action = 'get_vod_streams'; catAction = 'get_vod_categories'; }
      else if (t == 'series') { action = 'get_series'; catAction = 'get_series_categories'; }
      Uri endpoint(String action) => Uri.parse('$dnsApi/player_api.php').replace(queryParameters: {
        'username': widget.username, 'password': widget.password, 'action': action,
      });
      final catRes = await http.get(endpoint(catAction), headers: apiHeaders).timeout(const Duration(seconds: 20));
      if (!active()) return;
      stage = 'conteudos';
      final itemRes = await http.get(endpoint(action), headers: apiHeaders).timeout(const Duration(seconds: 30));
      if (!active()) return;
      if (itemRes.statusCode != 200) {
        fail('Conteudos: HTTP ${itemRes.statusCode}'); return;
      }
      final decoded = jsonDecode(itemRes.body);
      if (decoded is! List || decoded.any((e) => e is! Map)) {
        fail('Conteudos: formato JSON inesperado'); return;
      }
      List cats = [];
      String warning = '';
      if (catRes.statusCode != 200) {
        warning = 'Categorias: HTTP ${catRes.statusCode}';
      } else {
        try {
          final d = jsonDecode(catRes.body);
          if (d is List && d.every((e) => e is Map)) { cats = d; }
          else { warning = 'Categorias: formato JSON inesperado'; }
        } on FormatException { warning = 'Categorias: JSON invalido'; }
      }
      setState(() {
        categories = cats; allItems = decoded; loading = false;
        loadError = decoded.isEmpty ? 'API: lista de conteudos vazia${warning.isEmpty ? '' : ' | $warning'}' : warning;
      });
      if (scrollCtrl.hasClients) scrollCtrl.jumpTo(0);
    } on TimeoutException { fail('$stage: tempo de espera excedido'); }
      on HandshakeException { fail('$stage: erro TLS/certificado'); }
      on SocketException { fail('$stage: erro de rede/DNS'); }
      on http.ClientException { fail('$stage: falha de comunicacao HTTP'); }
      on FormatException { fail('$stage: resposta ou endereco invalido'); }
      catch (_) { fail('$stage: erro inesperado'); }
  }

  List get filtered => allItems.where((e) {
    final categoryMatches = selCat == 'all' || (selCat == 'favorites' ? favorites.contains(itemKey(e)) : (e['category_id'] ?? '').toString() == selCat);
    return categoryMatches && (e['name'] ?? '').toString().toLowerCase().contains(query.toLowerCase());
  }).toList();
  void resetScroll() { if (scrollCtrl.hasClients) scrollCtrl.jumpTo(0); }
  void selectCategory(String id) { setState(() { selCat = id; page = 0; }); resetScroll(); }
  String _urlLive(dynamic it, {String extension = 'ts'}){ final id=it['stream_id']??it['id']; return '$dnsVideo/live/${Uri.encodeComponent(widget.username)}/${Uri.encodeComponent(widget.password)}/$id.$extension'; }
  String _urlVod(dynamic it){ final id=it['stream_id']??it['id']; final ext = (it['container_extension'] ?? 'mp4').toString(); return '$dnsVideo/movie/${Uri.encodeComponent(widget.username)}/${Uri.encodeComponent(widget.password)}/$id.$ext'; }

  void _open(dynamic it){
    if(!_authorized || _leaving) return;
    if(tab=='series'){
      Navigator.push(context, MaterialPageRoute(builder:(_)=> SeriesPage(seriesId: (it['series_id']??it['id']).toString(), title: it['name']??'Serie', dns: dnsVideo, username: widget.username, password: widget.password)));
    } else if(tab=='vod'){
      Navigator.push(context, MaterialPageRoute(builder:(_)=> PlayerPage(title: it['name']??'Filme', url: _urlVod(it), type: 'vod')));
    } else {
      Navigator.push(context, MaterialPageRoute(builder:(_)=> PlayerPage(title: it['name']??'Canal', url: _urlLive(it), urlAlt: _urlLive(it, extension: 'm3u8'), type: 'live')));
    }
  }
  void _returnHome(){
    if (!mounted || _leaving) return;
    if (!widget.fromHome || !Navigator.of(context).canPop()) {
      _goBack();
      return;
    }
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _leaving = true;
    _authorized = false;
    _licenseTimer?.cancel();
    Navigator.of(context).pop();
  }

  void _goBack(){
    if(!mounted || _leaving) return;
    _leaving = true;
    _authorized = false;
    _licenseTimer?.cancel();
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder:(_)=> const WelcomePage()), (_) => false);
  }

  static const gold = Color(0xFFF0C778);
  static const background = Color(0xFF080808);
  static const panel = Color(0xFF171717);
  static const lineGold = Color(0xFFB48B4A);
  static const focusGold = Color(0xFFFFDF88);
  static const focusText = Color(0xFFFFE0A0);
  static const focusedPanel = Color(0xFF24211B);
  static const mutedText = Color(0xFFBFB8AA);
  static const selectedPanel = Color(0xFF2A261E);
  static const selectedBorder = Color(0xFFE8B95D);
  static bool _focused(Set<WidgetState> states) => states.contains(WidgetState.focused) || states.contains(WidgetState.hovered);
  static Color _buttonText(Set<WidgetState> states) =>
      states.contains(WidgetState.disabled) ? mutedText : _focused(states) ? focusText : gold;
  static final ButtonStyle tvButtonStyle = ButtonStyle(
    foregroundColor: WidgetStateProperty.resolveWith(_buttonText),
    iconColor: WidgetStateProperty.resolveWith(_buttonText),
    backgroundColor: WidgetStateProperty.resolveWith((states) => _focused(states) ? focusedPanel : panel),
    side: WidgetStateProperty.resolveWith((states) => BorderSide(
      color: states.contains(WidgetState.disabled) ? const Color(0xFF554A36) : _focused(states) ? focusGold : lineGold,
      width: _focused(states) ? 2.5 : 1,
    )),
    shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
    overlayColor: const WidgetStatePropertyAll(Color(0x12F0C778)),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
  );
  static ButtonStyle _listButtonStyle(bool selected) => tvButtonStyle.copyWith(
    alignment: Alignment.centerLeft,
    backgroundColor: WidgetStateProperty.resolveWith((states) =>
        _focused(states) ? focusedPanel : selected ? selectedPanel : panel),
    side: WidgetStateProperty.resolveWith((states) => BorderSide(
      color: _focused(states) ? focusGold : selected ? selectedBorder : lineGold,
      width: _focused(states) ? 2.5 : selected ? 1.5 : 1,
    )),
  );

  Widget _goldScrollbar(ScrollController controller, Widget child) => ScrollbarTheme(
    data: const ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(gold),
      trackColor: WidgetStatePropertyAll(focusedPanel),
    ),
    child: Scrollbar(controller: controller, thumbVisibility: true, child: child),
  );
  @override Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final sidebarWidth = (MediaQuery.sizeOf(context).width * .24)
        .clamp(112.0, 250.0).toDouble();
    final items = filtered;
    final pages = items.isEmpty ? 1 : (items.length / pageSize).ceil();
    final current = page.clamp(0, pages - 1).toInt();
    final visible = items.skip(current * pageSize).take(pageSize).toList();
    final allLabel = tab == 'live' ? l.allChannels : tab == 'vod' ? l.allMovies : l.allSeries;
    final section = tab == 'live' ? l.liveTv : tab == 'vod' ? l.movies : l.series;
    return PopScope(canPop: false, onPopInvoked: (didPop) { if (!didPop) _returnHome(); }, child: Scaffold(
      backgroundColor: background,
      body: CallbackShortcuts(bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): _returnHome,
        const SingleActivator(LogicalKeyboardKey.goBack): _returnHome,
      }, child: Shortcuts(shortcuts: <ShortcutActivator, Intent>{
        const SingleActivator(LogicalKeyboardKey.select): const ActivateIntent(),
        const SingleActivator(LogicalKeyboardKey.gameButtonA): const ActivateIntent(),
      }, child: FocusTraversalGroup(child: Column(children: [
        Padding(padding: const EdgeInsets.all(8), child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          TextButton.icon(style: tvButtonStyle, autofocus: true, onPressed: _returnHome, icon: const Icon(Icons.arrow_back), label: Text(l.home)),
          TextButton.icon(style: tvButtonStyle, onPressed: loading ? null : () => _loadTab(tab), icon: const Icon(Icons.refresh), label: Text(l.reload)),
          SizedBox(width: 240, child: TextField(controller: searchCtrl,
            style: const TextStyle(color: focusText),
            cursorColor: focusGold,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, color: gold),
              hintText: l.search, hintStyle: const TextStyle(color: mutedText),
              filled: true, fillColor: panel, isDense: true,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: lineGold)),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: focusGold, width: 2)),
            ), onChanged: (v) { setState(() { query = v; page = 0; }); resetScroll(); })),
          for (final entry in {'live': l.liveTv, 'vod': l.movies, 'series': l.series}.entries)
            ChoiceChip(
              label: Text(entry.value), selected: tab == entry.key,
              labelStyle: TextStyle(color: loading ? mutedText : gold),
              checkmarkColor: gold,
              color: WidgetStateProperty.resolveWith<Color?>((states) =>
                _focused(states) ? focusedPanel :
                  states.contains(WidgetState.selected) ? selectedPanel : panel),
              side: WidgetStateBorderSide.resolveWith((states) => BorderSide(
                color: _focused(states) ? focusGold :
                  states.contains(WidgetState.selected) ? selectedBorder : lineGold,
                width: _focused(states) ? 2.5 : 1,
              )),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              onSelected: loading ? null : (_) => _loadTab(entry.key)),
        ])),
        Expanded(child: Row(children: [
          SizedBox(width: sidebarWidth, child: ColoredBox(color: panel, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.all(16), child: Text(l.categories.toUpperCase(), style: const TextStyle(color: gold, fontWeight: FontWeight.bold))),
            Expanded(child: _goldScrollbar(categoryCtrl, ListView(controller: categoryCtrl, children: [
              categoryTile('favorites', l.favorites, icon: Icons.star), categoryTile('all', allLabel),
              for (final c in categories) categoryTile(c['category_id'].toString(), (c['category_name'] ?? '').toString()),
            ]))),
          ]))),
          Expanded(child: Column(children: [
            Padding(padding: const EdgeInsets.all(10), child: Text('$section · ${items.length}', style: const TextStyle(color: gold, fontSize: 18))),
            if (loadError.isNotEmpty) Padding(padding: const EdgeInsets.all(6), child: Text(l.error, style: const TextStyle(color: Colors.orangeAccent))),
            Expanded(child: loading ? const Center(child: CircularProgressIndicator(color: gold)) : visible.isEmpty ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(loadError.isEmpty ? '0' : l.error), if (loadError.isNotEmpty) TextButton(style: tvButtonStyle, onPressed: () => _loadTab(tab), child: Text(l.retry))])) : _goldScrollbar(scrollCtrl, GridView.builder(
              controller: scrollCtrl, padding: const EdgeInsets.all(12), itemCount: visible.length,
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 190, mainAxisExtent: tab == 'live' ? 160 : 235, crossAxisSpacing: 10, mainAxisSpacing: 10),
              itemBuilder: (context, i) {
                final item = visible[i];
                final image = (item['stream_icon'] ?? item['cover'] ?? '').toString();
                final name = (item['name'] ?? '').toString();
                return Card(color: panel, elevation: 0,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: lineGold)),
                  child: Column(children: [
                  Align(alignment: Alignment.topRight, child: IconButton(tooltip: l.favorites, onPressed: () => toggleFavorite(item), icon: Icon(favorites.contains(itemKey(item)) ? Icons.star : Icons.star_border, color: gold))),
                  Expanded(child: SizedBox(width: double.infinity, child: TextButton(onPressed: () => _open(item), style: tvButtonStyle.copyWith(
                    backgroundColor: WidgetStateProperty.resolveWith(
                      (states) => _focused(states) ? focusedPanel : Colors.transparent),
                    side: WidgetStateProperty.resolveWith(
                      (states) => BorderSide(
                        color: _focused(states) ? focusGold : Colors.transparent,
                        width: _focused(states) ? 2 : 0)),
                  ), child: Column(children: [
                    Expanded(child: Padding(padding: const EdgeInsets.all(8), child: image.startsWith('http') ? Image.network(image, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.tv)) : const Icon(Icons.tv))),
                    Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
                  ])))),
                ]));
              },
            ))),
            Padding(padding: const EdgeInsets.all(8), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              OutlinedButton(style: tvButtonStyle, onPressed: current > 0 ? () { setState(() => page = current - 1); resetScroll(); } : null, child: Text(l.previous)),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('${current + 1} / $pages', style: const TextStyle(color: mutedText))),
              OutlinedButton(style: tvButtonStyle, onPressed: current + 1 < pages ? () { setState(() => page = current + 1); resetScroll(); } : null, child: Text(l.next)),
            ])),
          ])),
        ])),
      ]))))));
  }
  Widget categoryTile(String id, String label, {IconData? icon}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    child: TextButton(
      style: _listButtonStyle(selCat == id).copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
      ),
      onPressed: () => selectCategory(id),
      child: Row(children: [
        if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
        Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis)),
        if (selCat == id) ...[const SizedBox(width: 6), const Icon(Icons.check, size: 18)],
      ]),
    ),
  );
}

class SeriesPage extends StatefulWidget{
  final String seriesId; final String title; final String dns; final String username; final String password;
  const SeriesPage({super.key, required this.seriesId, required this.title, required this.dns, required this.username, required this.password});
  @override State<SeriesPage> createState()=> _SState();
}
class _SState extends State<SeriesPage>{
  List episodes=[]; bool loading=true; String err=''; int focusIdx=0; final FocusNode focusNode=FocusNode(); final ScrollController scrollCtrl=ScrollController();
  @override void initState(){ super.initState(); _load(); WidgetsBinding.instance.addPostFrameCallback((_)=> focusNode.requestFocus()); }
  @override void dispose(){ focusNode.dispose(); scrollCtrl.dispose(); super.dispose(); }
  Future<void> _load() async{
    try{
      final url = '${widget.dns}/player_api.php?username=${Uri.encodeComponent(widget.username)}&password=${Uri.encodeComponent(widget.password)}&action=get_series_info&series_id=${widget.seriesId}';
      final res = await http.get(Uri.parse(url), headers: {'User-Agent':'Mozilla/5.0'}).timeout(const Duration(seconds:20));
      if(res.statusCode!=200) throw Exception('Status ${res.statusCode}');
      final data = jsonDecode(res.body); final eps = data['episodes'] as Map<String,dynamic>? ?? {};
      List all=[]; eps.forEach((season, list){ for(final ep in (list as List)){ all.add({...ep, 'season': season}); } });
      all.sort((a,b){ final sa = int.tryParse(a['season'].toString()) ?? 0; final sb = int.tryParse(b['season'].toString()) ?? 0; if(sa!=sb) return sa.compareTo(sb); final ea = int.tryParse(a['episode_num'].toString()) ?? 0; final eb = int.tryParse(b['episode_num'].toString()) ?? 0; return ea.compareTo(eb); });
      if(mounted) setState((){ episodes=all; loading=false; });
    }catch(e){ if(mounted) setState((){ err='Nao foi possivel carregar os episodios.'; loading=false; }); }
  }
  void _ensureVisible(){ WidgetsBinding.instance.addPostFrameCallback((_){ if(!scrollCtrl.hasClients) return; const double itemH = 72; final double offset = focusIdx * itemH; final double viewH = scrollCtrl.position.viewportDimension; final double cur = scrollCtrl.offset; if(offset < cur) scrollCtrl.animateTo(offset, duration: const Duration(milliseconds:200), curve: Curves.easeOut); else if(offset + itemH > cur + viewH) scrollCtrl.animateTo(offset + itemH - viewH, duration: const Duration(milliseconds:200), curve: Curves.easeOut); }); }
  KeyEventResult _onKey(FocusNode n, KeyEvent e){
    if(e is! KeyDownEvent) return KeyEventResult.ignored;
    if(e.logicalKey==LogicalKeyboardKey.goBack||e.logicalKey==LogicalKeyboardKey.escape){ Navigator.pop(context); return KeyEventResult.handled; }
    if(e.logicalKey==LogicalKeyboardKey.arrowUp){ if(focusIdx>0){ setState(()=> focusIdx--); _ensureVisible(); } return KeyEventResult.handled; }
    if(e.logicalKey==LogicalKeyboardKey.arrowDown){ if(focusIdx<episodes.length-1){ setState(()=> focusIdx++); _ensureVisible(); } return KeyEventResult.handled; }
    if(e.logicalKey==LogicalKeyboardKey.select||e.logicalKey==LogicalKeyboardKey.enter||e.logicalKey==LogicalKeyboardKey.gameButtonA){ if(episodes.isNotEmpty) _openEpisode(episodes[focusIdx]); return KeyEventResult.handled; }
    return KeyEventResult.ignored;
  }
  void _openEpisode(dynamic ep){
    final ext = (ep['container_extension'] ?? 'mkv').toString(); final epId = ep['id'];
    final url = '${widget.dns}/series/${Uri.encodeComponent(widget.username)}/${Uri.encodeComponent(widget.password)}/$epId.$ext';
    
    Navigator.push(context, MaterialPageRoute(builder:(_)=> PlayerPage(title: '${widget.title} - T${ep['season']} E${ep['episode_num']}', url: url, type: 'series')));
  }
  @override Widget build(BuildContext context){
    final l = AppLocalizations.of(context);
    return Scaffold(backgroundColor: const Color(0xFF080808), appBar: AppBar(backgroundColor: const Color(0xFF080808), title: Text(widget.title, style: const TextStyle(color: Color(0xFFF0C778), fontSize:14)), leading: IconButton(icon: const Icon(Icons.arrow_back, color: Color(0xFFF0C778)), onPressed:()=> Navigator.pop(context))),
      body: loading? const Center(child: CircularProgressIndicator(color: Color(0xFFF0C778)))
      : err.isNotEmpty? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[ Text(l.error, style: const TextStyle(color: Colors.red)), const SizedBox(height:12), ElevatedButton(onPressed:()=> Navigator.pop(context), child: Text(l.back)) ]))
      : episodes.isEmpty? const Center(child: Text('0', style: TextStyle(color: Colors.white)))
      : Focus(focusNode: focusNode, autofocus:true, onKeyEvent:_onKey, child: Column(children:[
          Container(color: const Color(0xFF171717), padding: const EdgeInsets.all(10), child: Row(children:[ Text('${focusIdx+1} / ${episodes.length}', style: const TextStyle(color: Color(0xFFF0C778), fontWeight: FontWeight.bold))])),
          Expanded(child: ListView.builder(controller: scrollCtrl, padding: const EdgeInsets.all(12), itemCount: episodes.length, itemBuilder:(ctx,i){
            final ep = episodes[i]; final ext = (ep['container_extension'] ?? 'mkv').toString(); final focused = i==focusIdx;
            return InkWell(onTap:(){ setState(()=> focusIdx=i); _openEpisode(ep); }, child: Container(margin: const EdgeInsets.only(bottom:8), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: focused? const Color(0xFF24211B): const Color(0xFF171717), borderRadius: BorderRadius.circular(8), border: Border.all(color: focused? const Color(0xFFF0C778): const Color(0xFFB48B4A), width: focused?3:1)), child: Row(children:[
              Container(width:48, height:48, decoration: BoxDecoration(color: focused? const Color(0xFFF0C778): const Color(0xFF24211B), borderRadius: BorderRadius.circular(24)), child: Center(child: Text('${ep['episode_num']}', style: TextStyle(color: focused? Colors.black: Colors.white, fontWeight: FontWeight.bold, fontSize:16)))),
              const SizedBox(width:12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[ Text('T${ep['season']} E${ep['episode_num']} - ${ep['title'] ?? '${ep['episode_num']}'}', style: TextStyle(color: focused? const Color(0xFFFFDF88): const Color(0xFFF0C778), fontWeight: FontWeight.bold)), Text('S${ep['season']} | $ext', style: const TextStyle(color: Color(0xFFBFB8AA), fontSize:11))])),
              const Icon(Icons.play_circle, color: Color(0xFFF0C778), size:32),
            ])));
          })),
        ])),
    );
  }
}
