// dashboard_page.dart - BUILD 203 - PLAYER IGUAL AO OUTRO APP - ExoPlayer completo
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';
import 'welcome_page.dart';

class DashboardPage extends StatefulWidget {
  final String dnsUrl; final String username; final String password; final String expireDate; final String mac;
  const DashboardPage({super.key, required this.mac, this.dnsUrl='http://tvallstream.net', this.username='appteste', this.password='ea2eac0aee', this.expireDate='2026-12-01'});
  @override State<DashboardPage> createState()=> _DState();
}

class _DState extends State<DashboardPage> {
  String tab='live'; List allItems=[]; List categories=[]; String selCat='all'; bool loading=true;
  int focusArea=2; int tabIndex=0; int catIndex=0; int gridIndex=0;
  final FocusNode screenFocus=FocusNode(); final ScrollController scrollCtrl=ScrollController();

  Map<String,String> get apiHeaders => {'User-Agent':'Mozilla/5.0','Accept':'application/json'};
  String get dnsPanel{ var d=widget.dnsUrl.trim(); if(d.endsWith('/')) d=d.substring(0,d.length-1); if(!d.startsWith('http')) d='http://$d'; return d; }
  String get dnsVideo => dnsPanel; String get dnsApi => dnsPanel;
  List<String> get tabNames=> ['live','vod','series'];

  @override void initState(){ super.initState(); _loadTab('live'); WidgetsBinding.instance.addPostFrameCallback((_)=> screenFocus.requestFocus()); }
  @override void dispose(){ screenFocus.dispose(); scrollCtrl.dispose(); super.dispose(); }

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

  Future<void> _loadTab(String t) async{
    final newIdx = tabNames.indexOf(t);
    setState((){ tab=t; tabIndex=newIdx; loading=true; selCat='all'; catIndex=0; gridIndex=0; focusArea=2; });
    try{
      String action='get_live_streams'; String catAction='get_live_categories';
      if(t=='vod'){ action='get_vod_streams'; catAction='get_vod_categories'; } else if(t=='series'){ action='get_series'; catAction='get_series_categories'; }
      String apiUrl = '$dnsApi/player_api.php?username=${widget.username}&password=${widget.password}&action=$action';
      String catUrl = '$dnsApi/player_api.php?username=${widget.username}&password=${widget.password}&action=$catAction';
      var catRes = await http.get(Uri.parse(catUrl), headers: apiHeaders).timeout(const Duration(seconds:20));
      var itemRes = await http.get(Uri.parse(apiUrl), headers: apiHeaders).timeout(const Duration(seconds:30));
      if(!mounted) return;
      if(itemRes.statusCode!=200){ setState((){ loading=false; allItems=[]; }); return; }
      List cats=[]; List items=[];
      try{ cats=jsonDecode(catRes.body) is List? jsonDecode(catRes.body):[]; }catch(_){}
      try{ final d=jsonDecode(itemRes.body); if(d is List) items=d; }catch(_){}
      setState((){ categories=cats; allItems=items; loading=false; if(scrollCtrl.hasClients) scrollCtrl.jumpTo(0); });
    }catch(e){ if(mounted) setState(()=> loading=false); }
  }

  List get filtered{ if(selCat=='all') return allItems; return allItems.where((e)=> (e['category_id']??'').toString()==selCat).toList(); }
  List get catList=> ['all', ...categories.map((c)=> c['category_id'].toString())];
  String _urlLive(dynamic it){ final id=it['stream_id']??it['id']; return '$dnsVideo/live/${widget.username}/${widget.password}/$id.m3u8'; }
  String _urlVod(dynamic it){ final id=it['stream_id']??it['id']; final ext = (it['container_extension'] ?? 'mp4').toString(); return '$dnsVideo/movie/${widget.username}/${widget.password}/$id.$ext'; }

  void _open(dynamic it){
    if(tab=='series'){
      Navigator.push(context, MaterialPageRoute(builder:(_)=> SeriesPage(seriesId: (it['series_id']??it['id']).toString(), title: it['name']??'Serie', dns: dnsVideo, username: widget.username, password: widget.password)));
    } else if(tab=='vod'){
      Navigator.push(context, MaterialPageRoute(builder:(_)=> PlayerPage(title: it['name']??'Filme', url: _urlVod(it), type: 'vod')));
    } else {
      Navigator.push(context, MaterialPageRoute(builder:(_)=> PlayerPage(title: it['name']??'Canal', url: _urlLive(it), type: 'live')));
    }
  }
  void _goBack(){ Navigator.pushReplacement(context, MaterialPageRoute(builder:(_)=> const WelcomePage())); }

  KeyEventResult _onKey(FocusNode n, KeyEvent e){
    if(e is! KeyDownEvent) return KeyEventResult.ignored;
    final items=filtered; const cols=6;
    if(e.logicalKey==LogicalKeyboardKey.goBack||e.logicalKey==LogicalKeyboardKey.escape){
      if(focusArea==2&&gridIndex>=cols){ setState(()=> gridIndex=0); _ensureVisible(); return KeyEventResult.handled; }
      if(focusArea!=2){ setState(()=> focusArea=2); return KeyEventResult.handled; }
      _goBack(); return KeyEventResult.handled;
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
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override Widget build(BuildContext context){
    final items=filtered;
    if(gridIndex>=items.length&&items.isNotEmpty) gridIndex=0;
    return PopScope(canPop: false, onPopInvoked: (didPop){ if(!didPop) _goBack(); }, child: Scaffold(backgroundColor: const Color(0xFF0A0A0A), body: Focus(focusNode: screenFocus, autofocus:true, onKeyEvent:_onKey, child: Column(children:[
      Container(color: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(horizontal:12, vertical:8), child: Row(children:[ const Text('TvAllStream', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)), const Spacer(), Text('BUILD 203 - ${widget.mac}', style: const TextStyle(color: Colors.black, fontSize:9)), const SizedBox(width:8), Text('Exp ${widget.expireDate}', style: const TextStyle(color: Colors.black, fontSize:9))])),
      Container(color: focusArea==0? const Color(0xFF3A3A00): const Color(0xFF1A1A1A), padding: const EdgeInsets.all(6), child: Row(children:[ _tabBtn(0,'live','LIVE ${tab=='live'?'(${allItems.length})':''}'), _tabBtn(1,'vod','FILMES'), _tabBtn(2,'series','SERIES'), const Spacer(), const Text('▲ CIMA=ABAS', style: TextStyle(color: Colors.yellow, fontSize:11, fontWeight: FontWeight.bold))])),
      Container(color: focusArea==1? const Color(0xFF3A3A00): const Color(0xFF1A1A1A), height:42, child: ListView(scrollDirection: Axis.horizontal, children:[ _catChip(0,'all','TODAS'), ...List.generate(categories.length, (i)=> _catChip(i+1, categories[i]['category_id'].toString(), (categories[i]['category_name']??'').toString()))])),
      Expanded(child: loading? const Center(child: CircularProgressIndicator(color: Color(0xFFFFD700))) : items.isEmpty? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[ const Text('Sem conteudo', style: TextStyle(color: Colors.white, fontSize:18, fontWeight: FontWeight.bold)), const SizedBox(height:12), ElevatedButton(onPressed:()=> _loadTab(tab), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700)), child: const Text('TENTAR DE NOVO', style: TextStyle(color: Colors.black))) ])) : GridView.builder(controller: scrollCtrl, padding: const EdgeInsets.all(10), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:6, childAspectRatio:0.72, crossAxisSpacing:8, mainAxisSpacing:10), itemCount: items.length, itemBuilder:(ctx,i){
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
      final url = '${widget.dns}/player_api.php?username=${widget.username}&password=${widget.password}&action=get_series_info&series_id=${widget.seriesId}';
      final res = await http.get(Uri.parse(url), headers: {'User-Agent':'Mozilla/5.0'}).timeout(const Duration(seconds:20));
      if(res.statusCode!=200) throw Exception('Status ${res.statusCode}');
      final data = jsonDecode(res.body); final eps = data['episodes'] as Map<String,dynamic>? ?? {};
      List all=[]; eps.forEach((season, list){ for(final ep in (list as List)){ all.add({...ep, 'season': season}); } });
      all.sort((a,b){ final sa = int.tryParse(a['season'].toString()) ?? 0; final sb = int.tryParse(b['season'].toString()) ?? 0; if(sa!=sb) return sa.compareTo(sb); final ea = int.tryParse(a['episode_num'].toString()) ?? 0; final eb = int.tryParse(b['episode_num'].toString()) ?? 0; return ea.compareTo(eb); });
      if(mounted) setState((){ episodes=all; loading=false; });
    }catch(e){ if(mounted) setState((){ err=e.toString(); loading=false; }); }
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
    final url = '${widget.dns}/series/${widget.username}/${widget.password}/$epId.$ext';
    final urlMp4 = '${widget.dns}/series/${widget.username}/${widget.password}/$epId.mp4';
    Navigator.push(context, MaterialPageRoute(builder:(_)=> PlayerPage(title: '${widget.title} - T${ep['season']} E${ep['episode_num']}', url: url, urlAlt: urlMp4, type: 'series')));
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

// PLAYER BUILD 203 - PLAYER IGUAL AO OUTRO APP - COM PROGRESSO + PAUSE + VOLTAR
class PlayerPage extends StatefulWidget{ final String title; final String url; final String? urlAlt; final String type; const PlayerPage({super.key, required this.title, required this.url, this.urlAlt, this.type='live'}); @override State<PlayerPage> createState()=> _PState(); }
class _PState extends State<PlayerPage>{
  VideoPlayerController? ctrl; String? err; bool ready=false; int attempt=0; String currentUrl=''; bool showControls=true;

  @override void initState(){ super.initState(); currentUrl = widget.url; _init(currentUrl); }

  VideoFormat _hint(String u){ if(u.endsWith('.m3u8')) return VideoFormat.hls; return VideoFormat.other; }

  Future<void> _init(String u) async{
    setState((){ currentUrl = u; err=null; ready=false; });
    try{
      final c = VideoPlayerController.networkUrl(
        Uri.parse(u),
        httpHeaders: {
          'User-Agent': 'VLC/3.0.20 LibVLC/3.0.20',
          'Referer': 'http://tvallstream.org/',
          'Origin': 'http://tvallstream.org',
          'Accept': '*/*',
        },
        formatHint: _hint(u),
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true, allowBackgroundPlayback: false),
      );
      await c.initialize().timeout(const Duration(seconds:30));
      await c.play();
      c.addListener((){ if(mounted) setState((){}); });
      if(mounted) setState((){ ctrl=c; ready=true; });
    }catch(e){
      if(attempt==0 && widget.urlAlt!=null && widget.urlAlt!=u){ attempt=1; _init(widget.urlAlt!); return; }
      if(attempt<=1 && u.startsWith('http://')){ attempt=2; _init(u.replaceFirst('http://','https://')); return; }
      if(attempt<=2 && u.startsWith('https://')){ attempt=3; _init(u.replaceFirst('https://','http://')); return; }
      if(mounted) setState(()=> err=e.toString());
    }
  }

  Future<void> _openExternal() async{
    try{
      final uri = Uri.parse(currentUrl);
      if(await canLaunchUrl(uri)){
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }catch(e){ setState(()=> err='Externo: $e'); }
  }

  String _format(Duration d){ String two(int n)=> n.toString().padLeft(2,'0'); return '${two(d.inMinutes)}:${two(d.inSeconds%60)}'; }

  @override void dispose(){ ctrl?.dispose(); super.dispose(); }

  @override Widget build(BuildContext context){
    return PopScope(canPop: true, child: Scaffold(backgroundColor: Colors.black, body: Center(child: err!=null? SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[
      const Icon(Icons.live_tv, color: Color(0xFFFFD700), size:48), const SizedBox(height:12), Text(widget.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize:16), textAlign: TextAlign.center), const SizedBox(height:12),
      Text('Tipo: ${widget.type} | Erro: $err', style: const TextStyle(color: Colors.redAccent, fontSize:10), textAlign: TextAlign.center), const SizedBox(height:6),
      SelectableText('URL: $currentUrl', style: const TextStyle(color: Colors.yellow, fontSize:9), textAlign: TextAlign.center), const SizedBox(height:20),
      SizedBox(width: double.infinity, child: ElevatedButton(onPressed:(){ setState(()=> attempt=0); _init(widget.url); }, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(vertical:16)), child: const Text('TENTAR DE NOVO', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize:16)))),
      const SizedBox(height:10),
      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _openExternal, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2196F3), padding: const EdgeInsets.symmetric(vertical:16)), child: const Text('ABRIR COM PLAYER DO SISTEMA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize:14)))),
      const SizedBox(height:10), SizedBox(width: double.infinity, child: ElevatedButton(onPressed:()=> Navigator.pop(context), style: ElevatedButton.styleFrom(backgroundColor: Colors.grey[800], padding: const EdgeInsets.symmetric(vertical:16)), child: const Text('VOLTAR PARA A LISTA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize:14)))),
    ])) : !ready? const Column(mainAxisAlignment: MainAxisAlignment.center, children:[CircularProgressIndicator(color: Color(0xFFFFD700)), SizedBox(height:12), Text('A ligar stream...', style: TextStyle(color: Colors.white))]) : GestureDetector(onTap:(){ setState(()=> showControls=!showControls); }, child: Stack(children:[
      Center(child: AspectRatio(aspectRatio: ctrl!.value.aspectRatio==0?16/9:ctrl!.value.aspectRatio, child: VideoPlayer(ctrl!))),
      if(showControls) Positioned.fill(child: Container(color: Colors.black54, child: Column(children:[
        // Top bar igual ao outro app
        Container(color: Colors.black87, padding: const EdgeInsets.symmetric(horizontal:12, vertical:8), child: Row(children:[ IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed:()=> Navigator.pop(context)), Expanded(child: Text(widget.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize:14), overflow: TextOverflow.ellipsis)), Text(widget.type.toUpperCase(), style: const TextStyle(color: Color(0xFFFFD700), fontSize:10))])),
        const Spacer(),
        // Center play/pause igual ao outro app
        Row(mainAxisAlignment: MainAxisAlignment.center, children:[
          IconButton(icon: const Icon(Icons.replay_10, color: Colors.white, size:36), onPressed:(){ final pos = ctrl!.value.position - const Duration(seconds:10); ctrl!.seekTo(pos<Duration.zero? Duration.zero: pos); }),
          const SizedBox(width:20),
          Container(decoration: const BoxDecoration(color: Color(0xFFFFD700), shape: BoxShape.circle), child: IconButton(icon: Icon(ctrl!.value.isPlaying? Icons.pause: Icons.play_arrow, color: Colors.black, size:36), onPressed:(){ setState((){ if(ctrl!.value.isPlaying) ctrl!.pause(); else ctrl!.play(); }); })),
          const SizedBox(width:20),
          IconButton(icon: const Icon(Icons.forward_10, color: Colors.white, size:36), onPressed:(){ final pos = ctrl!.value.position + const Duration(seconds:10); ctrl!.seekTo(pos); }),
        ]),
        const Spacer(),
        // Bottom bar com progresso igual ao outro app
        Container(color: Colors.black87, padding: const EdgeInsets.all(12), child: Column(children:[
          VideoProgressIndicator(ctrl!, allowScrubbing: true, colors: const VideoProgressColors(playedColor: Color(0xFFFFD700), bufferedColor: Colors.grey, backgroundColor: Colors.white24)),
          const SizedBox(height:8),
          Row(children:[
            Text(_format(ctrl!.value.position), style: const TextStyle(color: Colors.white, fontSize:12)),
            const Spacer(),
            Text(ctrl!.value.duration==Duration.zero? 'LIVE': _format(ctrl!.value.duration), style: const TextStyle(color: Colors.white, fontSize:12)),
            const Spacer(),
            ElevatedButton(onPressed:()=> Navigator.pop(context), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700)), child: const Text('VOLTAR', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold))),
          ]),
        ])),
      ]))),
    ])),
    )));
  }
}
