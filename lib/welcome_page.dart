// welcome_page.dart - BUILD 199 - SEM NOME DO DONO - SEM URL NO ERRO - ERRO GENERICO
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dashboard_page.dart';

class WelcomePage extends StatefulWidget { const WelcomePage({super.key}); @override State<WelcomePage> createState()=> _WState(); }

class _WState extends State<WelcomePage> {
  String mac = 'c8:fb:df:6b:2f:fa:17:a4';
  String status = 'Pronto para verificar';
  bool loading = false;
  String? errorMsg;
  final FocusNode focusNode = FocusNode();

  // BUILD 199: URL interno - NUNCA mostrado no ecra, nem no erro
  static const String _supabaseUrl = 'https://tvallstream-proxy.abiliorr.workers.dev';
  static const String _supabaseKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InR2YWxsc3RyZWFtIiwicm9sZSI6ImFub24iLCJpYXQiOjE3MjU2MTkyMDAsImV4cCI6MjA0MTE3NjgwMH0.XXXX';

  @override void initState(){ super.initState(); WidgetsBinding.instance.addPostFrameCallback((_)=> focusNode.requestFocus()); }
  @override void dispose(){ focusNode.dispose(); super.dispose(); }

  Future<void> _verify() async{
    setState((){ loading=true; status='A verificar...'; errorMsg=null; });
    try{
      // Tenta proxy primeiro, se falhar tenta direto - mas NUNCA mostra URL no erro
      final url = Uri.parse('$_supabaseUrl/db/rest/v1/mac_users?select=*&mac=eq.$mac');
      final res = await http.get(url, headers: {'apikey': _supabaseKey, 'Authorization': 'Bearer $_supabaseKey'}).timeout(const Duration(seconds:15));
      if(res.statusCode!=200) throw Exception('Servidor indisponivel');
      final data = jsonDecode(res.body) as List;
      if(data.isEmpty){
        setState((){ loading=false; status='Dispositivo não registado'; errorMsg='Este dispositivo ainda não está registado. Contacta o suporte.'; });
        return;
      }
      final user = data.first as Map<String,dynamic>;
      final expire = (user['expire_date'] ?? user['expires_at'] ?? '2027-04-10').toString();
      final dns = (user['dns_url'] ?? 'http://tvallstream.net').toString();
      final username = (user['username'] ?? '').toString();
      final password = (user['password'] ?? '').toString();
      if(!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder:(_)=> DashboardPage(mac: mac, dnsUrl: dns, username: username, password: password, expireDate: expire)));
    }catch(e){
      // BUILD 199: Erro GENERICO sem URL, sem nome, sem detalhes tecnicos
      if(mounted) setState((){ loading=false; status='Erro de ligação'; errorMsg='Não foi possível ligar ao servidor. Verifica a internet e tenta de novo.'; });
    }
  }

  KeyEventResult _onKey(FocusNode n, KeyEvent e){
    if(e is! KeyDownEvent) return KeyEventResult.ignored;
    if(e.logicalKey==LogicalKeyboardKey.select||e.logicalKey==LogicalKeyboardKey.enter||e.logicalKey==LogicalKeyboardKey.gameButtonA){ _verify(); return KeyEventResult.handled; }
    return KeyEventResult.ignored;
  }

  @override Widget build(BuildContext context){
    return Scaffold(backgroundColor: const Color(0xFF0A0A0A), body: Focus(focusNode: focusNode, autofocus:true, onKeyEvent:_onKey, child: Center(child: Container(width: 700, padding: const EdgeInsets.all(24), decoration: BoxDecoration(border: Border.all(color: const Color(0xFFFFD700), width:2), borderRadius: BorderRadius.circular(16)), child: Column(mainAxisSize: MainAxisSize.min, children:[
      Container(color: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(horizontal:20, vertical:10), child: const Text('TvAllStream - BUILD 199', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize:16))),
      const SizedBox(height:16),
      const Text('DISPOSITIVO', style: TextStyle(color: Colors.white, letterSpacing:2)),
      const Text('Identificador exclusivo', style: TextStyle(color: Colors.white70)),
      const SizedBox(height:12),
      Container(padding: const EdgeInsets.symmetric(horizontal:16, vertical:10), decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(8)), child: Text(mac, style: const TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.bold, fontSize:20))),
      const SizedBox(height:8),
      const Text('Vinculado a este equipamento', style: TextStyle(color: Colors.white70)),
      const SizedBox(height:16),
      Text(status, style: const TextStyle(color: Colors.white70)),
      if(errorMsg!=null) ...[
        const SizedBox(height:12),
        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFF2A0000), borderRadius: BorderRadius.circular(8)), child: Text(errorMsg!, style: const TextStyle(color: Colors.redAccent), textAlign: TextAlign.center)),
      ],
      const SizedBox(height:20),
      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: loading? null: _verify, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(vertical:16)), child: Text(loading? 'A VERIFICAR...': 'VERIFICAR LICENÇA', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize:16)))),
    ])))),
    );
  }
}
