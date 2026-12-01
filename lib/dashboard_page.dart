// dashboard_page.dart - BUILD 187 FINAL - TODOS FIXES JUNTOS - NAO QUEBRA NADA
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
  String tab='live'; List allItems=[]; List categories=[]; String selCat='all'; bool loading=true; String debugMsg='';
  int focusArea=2; int tabIndex=0; int catIndex=0; int gridIndex=0;
  final FocusNode screenFocus=FocusNode(); final ScrollController scrollCtrl=ScrollController();

  Map<String,String> get apiHeaders => {'User-Agent':'Mozilla/5.0 (Linux; Android 11; Android TV) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36','Accept':'application/json','Referer':'http://tvallstream.net/'};

  // USA DNS DO PAINEL - NAO INVENTA
  String get dnsPanel{ var d=widget.dnsUrl.trim(); if(d.endsWith('/')) d=d.substring(0,d.length-1); if(!d.startsWith('http')) d='http://$d'; return d; }
  String get dnsVideo{ var d=dnsPanel; if(d.contains('tvallstream.net')&&!d.contains('cf.')) d=d.replaceAll('tvallstream.net','cf.tvallstream.net'); return d; }
  String get dnsApi => dnsPanel; // API usa painel direto + User-Agent fix 451
  List<String> get tabNames=> ['live','vod','series'];

  @override void initState(){ super.initState(); _loadTab('live'); WidgetsBinding.instance.addPostFrameCallback((_)=> screenFocus.requestFocus()); }
  @override void dispose(){ screenFocus.dispose(); scrollCtrl.dispose(); super.dispose(); }

  Future<void> _loadTab(String t) async{
    final newIdx = tabNames.indexOf(t);
    setState((){ tab=t; tabIndex=newIdx; loading=true; selCat='all'; catIndex=0; gridIndex=0; focusArea=2; debugMsg='Painel: $dnsPanel | User: ${widget.username} | A carregar $t...'; });
    try{
      String action='get_live_streams'; String catAction='get_live_categories';
      if(t=='vod'){ action='get_vod_streams'; catAction='get_vod_categories'; } else if(t=='series'){ action='get_series'; catAction='get_series_categories'; }
      
      String apiUrl = '$dnsApi/player_api.php?username=${widget.username}&password=${widget.password}&action=$action';
      String catUrl = '$dnsApi/player_api.php?username=${widget.username}&password=${widget.password}&action=$catAction';
      
      var catRes = await http.get(Uri.parse(catUrl), headers: apiHeaders).timeout(const Duration(seconds:20));
      var itemRes = await http.get(Uri.parse(apiUrl), headers: apiHeaders).timeout(const Duration(seconds:30));

      // Se 451/403, tenta https do MESMO host do painel
      if(itemRes.statusCode==451 || itemRes.statusCode==403){
        final httpsApi = dnsApi.replaceAll('http://','https://');
        apiUrl = '$httpsApi/player_api.php?username=${widget.username}&password=${widget.password}&action=$action';
        catUrl = '$httpsApi/player_api.php?username=${widget.username}&password=${widget.password}&action=$catAction';
        catRes = await http.get(Uri.parse(catUrl), headers: apiHeaders).timeout(const Duration(seconds:20));
        itemRes = await http.get(Uri.parse(apiUrl), headers: apiHeaders).timeout(const Duration(seconds:30));
      }

      if(!mounted) return;
      if(itemRes.statusCode!=200){
        setState((){ loading=false; allItems=[]; debugMsg='ERRO ${itemRes.statusCode} - API: $apiUrl - User: ${widget.username} - Painel: $dnsPanel - Pode ser conta expirada ou bloqueada'; });
        return;
      }

      List cats=[]; List items=[];
      try{ cats=jsonDecode(catRes.body) is List? jsonDecode(catRes.body):[]; }catch(_){ cats=[]; }
      try{ final d=jsonDecode(itemRes.body); if(d is List) items=d; }catch(e){ debugMsg='JSON erro: $e'; }

      setState((){
        categories=cats; allItems=items; loading=false;
        if(items.isEmpty) debugMsg='API 200 mas 0 itens - User: ${widget.username} sem conteudo LIVE - Muda user no Supabase public_mac_users para MAC $dnsPanel';
        else debugMsg='${items.length} canais LIVE via ${widget.username} @ $dnsPanel';
      });
    }catch(e){ if(mounted) setState((){ loading=false; debugMsg='ERRO: $e | Painel: $dnsPanel'; }); }
  }

  List get filtered{ if(selCat=='all') return allItems; return allItems.where((e)=> (e['category_id']??'').toString()==selCat).toList(); }
  List get catList=> ['all', ...categories.map((c)=> c['category_id'].toString())];

  String _url(dynamic it){
    final id=it['stream_id']??it['series_id']??it['id'];
    if(tab=='live') return '$dnsVideo/live/${widget.username}/${widget.password}/$id.m3u8';
    if(tab=='vod') return '$dnsVideo/movie/${widget.username}/${widget.password}/$id.mp4';
    return '$dnsVideo/series/${widget.username}/${widget.password}/$id.mp4';
  }
  void _open(dynamic it){ Navigator.push(context, MaterialPageRoute(builder:(_)=> PlayerPage(title: it['name']??'Canal', url: _url(it)))); }
  void _goBack(){ Navigator.pushReplacement(context, MaterialPageRoute(builder:(_)=> const WelcomePage())); }

  // NAV FACIL: 1x CIMA = ABAS (FILMES/SERIES) - NAO VOLTA PARA LIVE
  KeyEventResult _onKey(FocusNode n, KeyEvent e){
    if(e is! KeyDownEvent) return KeyEventResult.ignored;
    final items=filtered; const cols=6;
    if(e.logicalKey==LogicalKeyboardKey.goBack||e.logicalKey==LogicalKeyboardKey.escape){
      if(focusArea==2&&gridIndex>=cols){ setState(()=> gridIndex=0); return KeyEventResult.handled; }
      if(focusArea!=2){ setState(()=> focusArea=2); return KeyEventResult.handled; }
      _goBack(); return KeyEventResult.handled;
    }
    if(e.logicalKey==LogicalKeyboardKey.arrowUp){
      if(focusArea==2){ if(gridIndex<cols) setState(()=> focusArea=0); else setState(()=> gridIndex-=cols); }
      else if(focusArea==1) setState(()=> focusArea=0);
      return KeyEventResult.handled;
    }
    if(e.logicalKey==LogicalKeyboardKey.arrowDown){
      if(focusArea==0) setState(()=> focusArea=1);
      else if(focusArea==1) setState(()=> focusArea=2);
      else if(focusArea==2&&gridIndex+cols<items.length) setState(()=> gridIndex+=cols);
      return KeyEventResult.handled;
    }
    if(e.logicalKey==LogicalKeyboardKey.arrowLeft){
      if(focusArea==0&&tabIndex>0) setState(()=> tabIndex--);
      else if(focusArea==1&&catIndex>0) setState(()=> catIndex--);
      else if(focusArea==2&&gridIndex>0) setState(()=> gridIndex--);
      else if(focusArea==2&&gridIndex==0) setState(()=> focusArea=0);
      return KeyEventResult.handled;
    }
    if(e.logicalKey==LogicalKeyboardKey.arrowRight){
      if(focusArea==0&&tabIndex<2) setState(()=> tabIndex++);
      else if(focusArea==1&&catIndex<catList.length-1) setState(()=> catIndex++);
      else if(focusArea==2&&gridIndex<items.length-1) setState(()=> gridIndex++);
      return KeyEventResult.handled;
    }
    if(e.logicalKey==LogicalKeyboardKey.select||e.logicalKey==LogicalKeyboardKey.enter||e.logicalKey==LogicalKeyboardKey.gameButtonA){
      if(focusArea==0) _loadTab(tabNames[tabIndex]);
      else if(focusArea==1){ setState((){ selCat=catList[catIndex]; gridIndex=0; focusArea=2; }); }
      else if(items.isNotEmpty&&gridIndex<items.length) _open(items[gridIndex]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override Widget build(BuildContext context){
    final items=filtered;
    if(gridIndex>=items.length&&items.isNotEmpty) gridIndex=0;
    // NAO fazer tabIndex = indexOf(tab) aqui - senao volta sempre para LIVE!
    return PopScope(canPop: false, onPopInvoked: (didPop){ if(!didPop) _goBack(); }, child: Scaffold(backgroundColor: const Color(0xFF0A0A0A), body: Focus(focusNode: screenFocus, autofocus:true, onKeyEvent:_onKey, child: Column(children:[
      Container(color: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(horizontal:12, vertical:8), child: Row(children:[ const Text('TvAllStream', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)), const Spacer(), Text('BUILD 187 FINAL - ${widget.mac}', style: const TextStyle(color: Colors.black, fontSize:9)), const SizedBox(width:8), Text('Exp ${widget.expireDate}', style: const TextStyle(color: Colors.black, fontSize:9))])),
      Container(color: focusArea==0? const Color(0xFF3A3A00): const Color(0xFF1A1A1A), padding: const EdgeInsets.all(6), child: Row(children:[ _tabBtn(0,'live','LIVE ${tab=='live'?'(${allItems.length})':''}'), _tabBtn(1,'vod','FILMES'), _tabBtn(2,'series','SERIES'), const Spacer(), const Text('▲ CIMA=ABAS • ◀▶+OK', style: TextStyle(color: Colors.yellow, fontSize:11, fontWeight: FontWeight.bold))])),
      Container(color: focusArea==1? const Color(0xFF3A3A00): const Color(0xFF1A1A1A), height:42, child: ListView(scrollDirection: Axis.horizontal, children:[ _catChip(0,'all','TODAS'), ...List.generate(categories.length, (i)=> _catChip(i+1, categories[i]['category_id'].toString(), (categories[i]['category_name']??'').toString()))])),
      if(debugMsg.isNotEmpty) Container(color: allItems.isEmpty? const Color(0xFF2A0000): const Color(0xFF002A00), padding: const EdgeInsets.all(6), child: Text(debugMsg, style: TextStyle(color: allItems.isEmpty? Colors.redAccent: Colors.greenAccent, fontSize:10), textAlign: TextAlign.center)),
      Expanded(child: loading? const Center(child: CircularProgressIndicator(color: Color(0xFFFFD700))) : items.isEmpty? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[ const Text('Sem conteudo', style: TextStyle(color: Colors.white, fontSize:18, fontWeight: FontWeight.bold)), const SizedBox(height:8), Text('Painel DNS: $dnsPanel\nUser: ${widget.username}', style: const TextStyle(color: Colors.yellow, fontSize:11), textAlign: TextAlign.center), const SizedBox(height:12), ElevatedButton(onPressed:()=> _loadTab(tab), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700)), child: const Text('TENTAR DE NOVO', style: TextStyle(color: Colors.black))) ])) : GridView.builder(controller: scrollCtrl, padding: const EdgeInsets.all(10), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:6, childAspectRatio:0.78, crossAxisSpacing:8, mainAxisSpacing:8), itemCount: items.length, itemBuilder:(ctx,i){
        final it=items[i]; final icon=(it['stream_icon']??it['cover']??'').toString(); final has=icon.isNotEmpty&&icon.startsWith('http')&&!icon.toLowerCase().contains('lux'); final focused=focusArea==2&&i==gridIndex;
        return InkWell(onTap:(){ setState((){ focusArea=2; gridIndex=i; }); _open(it); }, child: Container(decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(8), border: Border.all(color: focused? const Color(0xFFFFD700): Colors.white12, width: focused?4:1)), child: Column(children:[
          Expanded(child: ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(8)), child: has? Image.network(icon, fit: BoxFit.cover, width: double.infinity, errorBuilder:(_,__,___)=> _fb(it)): _fb(it))),
          Padding(padding: const EdgeInsets.all(4), child: Text(it['name']??'', maxLines:2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(color: focused? const Color(0xFFFFD700): Colors.white, fontSize:10, fontWeight: focused? FontWeight.bold: FontWeight.normal))),
        ])));
      })),
      Container(color: const Color(0xFF1A1A1A), padding: const EdgeInsets.symmetric(horizontal:12, vertical:6), child: Row(children:[ Text('PAINEL DNS: $dnsPanel', style: const TextStyle(color: Color(0xFFFFD700), fontSize:9)), const Spacer(), const Text('BACK=VOLTA ATIVACAO', style: TextStyle(color: Colors.grey, fontSize:10))])),
    ])))); 
  }
  Widget _fb(dynamic it){ final n=(it['name']??'?').toString(); final l=n.trim().isNotEmpty? n.trim()[0].toUpperCase():'?'; return Container(color: const Color(0xFF2A2A2A), child: Center(child: Text(l, style: const TextStyle(color: Color(0xFFFFD700), fontSize:26, fontWeight: FontWeight.bold)))); }
  Widget _tabBtn(int idx,String id,String label){ final sel=tab==id; final focused=focusArea==0&&tabIndex==idx; return Padding(padding: const EdgeInsets.symmetric(horizontal:3), child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: sel? const Color(0xFFFFD700): (focused? Colors.white: Colors.grey[800]), padding: const EdgeInsets.symmetric(horizontal:18, vertical:10), side: focused? const BorderSide(color: Colors.white, width:4): BorderSide.none), onPressed:(){ setState(()=> tabIndex=idx); _loadTab(id); }, child: Text(label, style: TextStyle(color: sel? Colors.black: (focused? Colors.black: Colors.white), fontWeight: FontWeight.bold, fontSize:13)))); }
  Widget _catChip(int idx,String id,String label){ final sel=selCat==id; final focused=focusArea==1&&catIndex==idx; return Padding(padding: const EdgeInsets.symmetric(horizontal:3), child: ChoiceChip(label: Text(label, style: TextStyle(color: sel? Colors.black: (focused? Colors.black: Colors.white), fontSize:11)), selected:sel, selectedColor: const Color(0xFFFFD700), backgroundColor: focused? Colors.white: const Color(0xFF2A2A2A), side: focused? const BorderSide(color: Colors.white, width:3): BorderSide.none, onSelected:(_)=> setState((){ selCat=id; catIndex=idx; gridIndex=0; focusArea=2; }))); }
}

class PlayerPage extends StatefulWidget{ final String title; final String url; const PlayerPage({super.key, required this.title, required this.url}); @override State<PlayerPage> createState()=> _PState(); }
class _PState extends State<PlayerPage>{
  VideoPlayerController? ctrl; String? err; bool ready=false;
  @override void initState(){ super.initState(); _init(); }
  Future<void> _init() async{
    try{
      // HLS puro - NAO usa .ts - NAO abre Downloader
      final c = VideoPlayerController.networkUrl(Uri.parse(widget.url), videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
      await c.initialize().timeout(const Duration(seconds:20)); await c.play();
      if(mounted) setState((){ ctrl=c; ready=true; });
    }catch(e){ if(mounted) setState(()=> err=e.toString()); }
  }
  Future<void> _openVLC() async{ try{ final uri=Uri.parse(widget.url); bool ok=await launchUrl(uri, mode: LaunchMode.externalApplication); if(!ok&&mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Instala VLC ou MX Player'))); }catch(e){ if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro VLC: $e'))); } }
  @override void dispose(){ ctrl?.dispose(); super.dispose(); }
  @override Widget build(BuildContext context){
    return PopScope(canPop: true, child: Scaffold(backgroundColor: Colors.black, appBar: AppBar(backgroundColor: Colors.black, title: Text(widget.title, style: const TextStyle(color: Colors.white, fontSize:14)), leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed:()=> Navigator.pop(context))),
      body: Center(child: err!=null? SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[
        const Icon(Icons.live_tv, color: Color(0xFFFFD700), size:48), const SizedBox(height:12), Text(widget.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize:16), textAlign: TextAlign.center), const SizedBox(height:12),
        Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(8)), child: SelectableText(widget.url, style: const TextStyle(color: Colors.yellow, fontSize:10))), const SizedBox(height:8),
        Text('Erro: $err', style: const TextStyle(color: Colors.redAccent, fontSize:11), textAlign: TextAlign.center), const SizedBox(height:20),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed:_openVLC, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(vertical:16)), child: const Text('ABRIR NO VLC', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize:16)))),
        const SizedBox(height:10), SizedBox(width: double.infinity, child: ElevatedButton(onPressed:()=> Navigator.pop(context), child: const Text('VOLTAR'))),
      ])) : !ready? const Column(mainAxisAlignment: MainAxisAlignment.center, children:[CircularProgressIndicator(color: Color(0xFFFFD700)), SizedBox(height:12), Text('A ligar stream HLS...', style: TextStyle(color: Colors.white))]) : Column(children:[
        Expanded(child: Center(child: AspectRatio(aspectRatio: ctrl!.value.aspectRatio==0?16/9:ctrl!.value.aspectRatio, child: VideoPlayer(ctrl!)))),
        Container(color: const Color(0xFF1A1A1A), padding: const EdgeInsets.all(10), child: Row(children:[ ElevatedButton(onPressed:(){ setState((){ if(ctrl!.value.isPlaying) ctrl!.pause(); else ctrl!.play(); }); }, child: Text(ctrl!.value.isPlaying?'PAUSE':'PLAY')), const SizedBox(width:8), ElevatedButton(onPressed:_openVLC, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700)), child: const Text('VLC', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold))), const Spacer(), ElevatedButton(onPressed:()=> Navigator.pop(context), child: const Text('VOLTAR'))])),
      ])),
    ));
  }
}
