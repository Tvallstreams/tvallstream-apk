// dashboard_page.dart - BUILD 228 WINDOWS
import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'player_page.dart';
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
  int focusArea=2; int tabIndex=0; int catIndex=0; int gridIndex=0;
  final FocusNode screenFocus=FocusNode(); final ScrollController scrollCtrl=ScrollController();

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
    tabIndex = tabNames.indexOf(tab);
    _start();
    _licenseTimer = Timer.periodic(const Duration(seconds: 60), (_) => _checkLicense());
    WidgetsBinding.instance.addPostFrameCallback((_) { if(mounted) screenFocus.requestFocus(); });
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
  @override void dispose(){ _licenseTimer?.cancel(); screenFocus.dispose(); scrollCtrl.dispose(); super.dispose(); }

  void _ensureVisible(){
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(!scrollCtrl.hasClients) return;
      const cols=6; final row = gridIndex ~/ cols; const double itemHeight = 440;
      final double offset = row * itemHeight; final double viewH = scrollCtrl.position.viewportDimension; final double current = scrollCtrl.offset;
      double target = current;
      if(offset < current) target = offset;
      else if(offset + itemHeight > current + viewH) target = offset + itemHeight - viewH + 20;
      else return;
      if(target<0) target=0; if(target>scrollCtrl.position.maxScrollExtent) target=scrollCtrl.position.maxScrollExtent;
      scrollCtrl.animateTo(target, duration: const Duration(milliseconds:250), curve: Curves.easeOut);
    });
  }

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
      tab = t; tabIndex = tabNames.indexOf(t); loading = true;
      selCat = 'all'; catIndex = 0; gridIndex = 0; focusArea = 2;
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

  List get filtered{ if(selCat=='all') return allItems; return allItems.where((e)=> (e['category_id']??'').toString()==selCat).toList(); }
  List get catList=> ['all', ...categories.map((c)=> c['category_id'].toString())];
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

  KeyEventResult _onKey(FocusNode n, KeyEvent e){
    if(e is! KeyDownEvent) return KeyEventResult.ignored;
    final items=filtered; const cols=6;
    if(e.logicalKey==LogicalKeyboardKey.goBack||e.logicalKey==LogicalKeyboardKey.escape){
      _returnHome(); return KeyEventResult.handled;
    }
    if(e.logicalKey==LogicalKeyboardKey.arrowUp){
      if(focusArea==2){ if(gridIndex<cols) setState(()=> focusArea=0); else { setState(()=> gridIndex-=cols); _ensureVisible(); } }
      else if(focusArea==1) setState(()=> focusArea=0);
      return KeyEventResult.handled;
    }
    if(e.logicalKey==LogicalKeyboardKey.arrowDown){
      if(focusArea==0) setState(()=> focusArea=1);
      else if(focusArea==1) setState(()=> focusArea=2);
      else if(focusArea==2&&gridIndex+cols<items.length){ setState(()=> gridIndex+=cols); _ensureVisible(); }
      return KeyEventResult.handled;
    }
    if(e.logicalKey==LogicalKeyboardKey.arrowLeft){
      if(focusArea==0&&tabIndex>0) setState(()=> tabIndex--);
      else if(focusArea==1&&catIndex>0) setState(()=> catIndex--);
      else if(focusArea==2&&gridIndex>0){ setState(()=> gridIndex--); _ensureVisible(); }
      else if(focusArea==2&&gridIndex==0) setState(()=> focusArea=0);
      return KeyEventResult.handled;
    }
    if(e.logicalKey==LogicalKeyboardKey.arrowRight){
      if(focusArea==0&&tabIndex<2) setState(()=> tabIndex++);
      else if(focusArea==1&&catIndex<catList.length-1) setState(()=> catIndex++);
      else if(focusArea==2&&gridIndex<items.length-1){ setState(()=> gridIndex++); _ensureVisible(); }
      return KeyEventResult.handled;
    }
    if(e.logicalKey==LogicalKeyboardKey.select||e.logicalKey==LogicalKeyboardKey.enter||e.logicalKey==LogicalKeyboardKey.gameButtonA){
      if(focusArea==0) _loadTab(tabNames[tabIndex]);
      else if(focusArea==1){ setState((){ selCat=catList[catIndex]; gridIndex=0; focusArea=2; }); _ensureVisible(); }
      else if(items.isNotEmpty&&gridIndex<items.length) _open(items[gridIndex]);
      else if(!loading && items.isEmpty) _loadTab(tab);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override Widget build(BuildContext context){
    final items=filtered;
    if(gridIndex>=items.length&&items.isNotEmpty) gridIndex=0;
    return PopScope(canPop: false, onPopInvoked: (didPop){ if(!didPop) _returnHome(); }, child: Scaffold(backgroundColor: const Color(0xFF0A0A0A), body: Focus(focusNode: screenFocus, autofocus:true, onKeyEvent:_onKey, child: Column(children:[
      Container(color: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(horizontal:12, vertical:8), child: Row(children:[ TextButton.icon(onPressed: _returnHome, icon: const Icon(Icons.arrow_back, color: Colors.black), label: const Text('HOME', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold))), const SizedBox(width: 8), const Text('TvAllStream', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)), const Spacer(), Text('BUILD 228 WINDOWS', style: const TextStyle(color: Colors.black, fontSize:9)), const SizedBox(width:8), Text('Exp ${widget.expireDate}', style: const TextStyle(color: Colors.black, fontSize:9))])),
      Container(color: focusArea==0? const Color(0xFF3A3A00): const Color(0xFF1A1A1A), padding: const EdgeInsets.all(6), child: Row(children:[ _tabBtn(0,'live','LIVE ${tab=='live'?'(${allItems.length})':''}'), _tabBtn(1,'vod','FILMES'), _tabBtn(2,'series','SERIES'), const Spacer(), const Text('▲ CIMA=ABAS', style: TextStyle(color: Colors.yellow, fontSize:11, fontWeight: FontWeight.bold))])),
      Container(color: focusArea==1? const Color(0xFF3A3A00): const Color(0xFF1A1A1A), height:42, child: ListView(scrollDirection: Axis.horizontal, children:[ _catChip(0,'all','TODAS'), ...List.generate(categories.length, (i)=> _catChip(i+1, categories[i]['category_id'].toString(), (categories[i]['category_name']??'').toString()))])),
      Expanded(child: loading? const Center(child: CircularProgressIndicator(color: Color(0xFFFFD700))) : items.isEmpty? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[ Text(loadError.isEmpty ? 'Sem conteudo' : loadError, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize:18, fontWeight: FontWeight.bold)), const SizedBox(height:12), ElevatedButton(onPressed:()=> _loadTab(tab), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700)), child: const Text('TENTAR DE NOVO', style: TextStyle(color: Colors.black))) ])) : GridView.builder(controller: scrollCtrl, padding: const EdgeInsets.all(10), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:6, childAspectRatio:0.72, crossAxisSpacing:8, mainAxisSpacing:10), itemCount: items.length, itemBuilder:(ctx,i){
        final it=items[i]; final icon=(it['stream_icon']??it['cover']??'').toString(); final has=icon.isNotEmpty&&icon.startsWith('http')&&!icon.toLowerCase().contains('lux'); final focused=focusArea==2&&i==gridIndex;
        return InkWell(onTap:(){ setState((){ focusArea=2; gridIndex=i; }); _ensureVisible(); _open(it); }, child: Container(decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(8), border: Border.all(color: focused? const Color(0xFFFFD700): Colors.white12, width: focused?4:1)), child: Column(children:[
          Expanded(child: ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(8)), child: Container(color: Colors.black, child: has? Image.network(icon, fit: BoxFit.contain, width: double.infinity, errorBuilder:(_,__,___)=> _fb(it)): _fb(it)))),
          Padding(padding: const EdgeInsets.all(4), child: Text(it['name']??'', maxLines:2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(color: focused? const Color(0xFFFFD700): Colors.white, fontSize:10, fontWeight: focused? FontWeight.bold: FontWeight.normal))),
        ])));
      })),
      Container(color: const Color(0xFF1A1A1A), padding: const EdgeInsets.symmetric(horizontal:12, vertical:6), child: Row(children:[ Text('Item ${items.isEmpty?0:gridIndex+1} de ${items.length}', style: const TextStyle(color: Color(0xFFFFD700), fontSize:10, fontWeight: FontWeight.bold)), const Spacer(), const Text('▼ DESCE PARA VER MAIS', style: TextStyle(color: Colors.grey, fontSize:10))])),
    ])))); 
  }
  Widget _fb(dynamic it){ final n=(it['name']??'?').toString(); final l=n.trim().isNotEmpty? n.trim()[0].toUpperCase():'?'; return Container(color: const Color(0xFF2A2A2A), child: Center(child: Text(l, style: const TextStyle(color: Color(0xFFFFD700), fontSize:26, fontWeight: FontWeight.bold)))); }
  Widget _tabBtn(int idx,String id,String label){ final sel=tab==id; final focused=focusArea==0&&tabIndex==idx; return Padding(padding: const EdgeInsets.symmetric(horizontal:3), child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: sel? const Color(0xFFFFD700): (focused? Colors.white: Colors.grey[800]), padding: const EdgeInsets.symmetric(horizontal:18, vertical:10), side: focused? const BorderSide(color: Colors.white, width:4): BorderSide.none), onPressed:(){ setState(()=> tabIndex=idx); _loadTab(id); }, child: Text(label, style: TextStyle(color: sel? Colors.black: (focused? Colors.black: Colors.white), fontWeight: FontWeight.bold, fontSize:13)))); }
  Widget _catChip(int idx,String id,String label){ final sel=selCat==id; final focused=focusArea==1&&catIndex==idx; return Padding(padding: const EdgeInsets.symmetric(horizontal:3), child: ChoiceChip(label: Text(label, style: TextStyle(color: sel? Colors.black: (focused? Colors.black: Colors.white), fontSize:11)), selected:sel, selectedColor: const Color(0xFFFFD700), backgroundColor: focused? Colors.white: const Color(0xFF2A2A2A), side: focused? const BorderSide(color: Colors.white, width:3): BorderSide.none, onSelected:(_)=> setState((){ selCat=id; catIndex=idx; gridIndex=0; focusArea=2; }))); }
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
    return Scaffold(backgroundColor: const Color(0xFF0A0A0A), appBar: AppBar(backgroundColor: Colors.black, title: Text(widget.title, style: const TextStyle(color: Colors.white, fontSize:14)), leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed:()=> Navigator.pop(context))),
      body: loading? const Center(child: CircularProgressIndicator(color: Color(0xFFFFD700)))
      : err.isNotEmpty? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[ Text('Erro: $err', style: const TextStyle(color: Colors.red)), const SizedBox(height:12), ElevatedButton(onPressed:()=> Navigator.pop(context), child: const Text('VOLTAR')) ]))
      : episodes.isEmpty? const Center(child: Text('Sem episodios', style: TextStyle(color: Colors.white)))
      : Focus(focusNode: focusNode, autofocus:true, onKeyEvent:_onKey, child: Column(children:[
          Container(color: const Color(0xFF1A1A1A), padding: const EdgeInsets.all(10), child: Row(children:[ Text('${episodes.length} episodios - Episodio ${focusIdx+1} de ${episodes.length}', style: const TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.bold)), const Spacer(), const Text('▲▼ NAVEGA • OK ABRE • BACK VOLTA', style: TextStyle(color: Colors.grey, fontSize:10))])),
          Expanded(child: ListView.builder(controller: scrollCtrl, padding: const EdgeInsets.all(12), itemCount: episodes.length, itemBuilder:(ctx,i){
            final ep = episodes[i]; final ext = (ep['container_extension'] ?? 'mkv').toString(); final focused = i==focusIdx;
            return InkWell(onTap:(){ setState(()=> focusIdx=i); _openEpisode(ep); }, child: Container(margin: const EdgeInsets.only(bottom:8), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: focused? const Color(0xFF3A3A00): const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(8), border: Border.all(color: focused? const Color(0xFFFFD700): Colors.white12, width: focused?3:1)), child: Row(children:[
              Container(width:48, height:48, decoration: BoxDecoration(color: focused? const Color(0xFFFFD700): Colors.grey[800], borderRadius: BorderRadius.circular(24)), child: Center(child: Text('${ep['episode_num']}', style: TextStyle(color: focused? Colors.black: Colors.white, fontWeight: FontWeight.bold, fontSize:16)))),
              const SizedBox(width:12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[ Text('T${ep['season']} E${ep['episode_num']} - ${ep['title'] ?? 'Episodio ${ep['episode_num']}'}', style: TextStyle(color: focused? const Color(0xFFFFD700): Colors.white, fontWeight: FontWeight.bold)), Text('Temporada ${ep['season']} | $ext', style: const TextStyle(color: Colors.grey, fontSize:11))])),
              const Icon(Icons.play_circle, color: Color(0xFFFFD700), size:32),
            ])));
          })),
        ])),
    );
  }
}

