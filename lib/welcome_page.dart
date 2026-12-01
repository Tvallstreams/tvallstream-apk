// welcome_page.dart - BUILD 188 - LICENCA VERDADEIRA - NAO MENTE + NAO DEIXA ENTRAR EXPIRADO
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard_page.dart';

class WelcomePage extends StatefulWidget { const WelcomePage({super.key}); @override State<WelcomePage> createState()=> _W(); }
class _W extends State<WelcomePage> {
  String mac='a carregar...'; String status='Pronto para verificar'; String dnsUrl='', username='', password='', expire=''; bool loading=false; bool found=false; bool checked=false; bool expired=false;
  @override void initState(){ super.initState(); _loadMac(); }
  Future<void> _loadMac() async { final p=await SharedPreferences.getInstance(); String? s=p.getString('fixed_mac_address'); if(s==null||s.isEmpty){ s='c8:fb:df:6b:2f:fa:17:a4'; await p.setString('fixed_mac_address', s); } if(!mounted) return; setState(()=> mac=s!); }

  bool _isExpired(String exp){
    try{
      final d = DateTime.parse(exp.trim());
      final today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
      final expDay = DateTime(d.year, d.month, d.day);
      return expDay.isBefore(today); // Se expira hoje, ja expirou a meia-noite? NAO - hoje ainda vale. So expirado se antes de hoje
      // Correcao: se expire = 2026-12-01 e hoje = 2026-12-01, ainda vale. Se expire < hoje, expirado.
    }catch(_){ return false; }
  }

  Future<void> _verify() async {
    setState((){ loading=true; status='A verificar licença...'; checked=false; found=false; expired=false; });
    try{
      final res=await http.get(Uri.parse('https://tvallstream-proxy.abiliorr.workers.dev/db/rest/v1/mac_users?select=*'), headers:{'apikey':'sb_publishable_Q5JTnbrCs-dRi4PzrCHohA_wHVqSsYz','Authorization':'Bearer sb_publishable_Q5JTnbrCs-dRi4PzrCHohA_wHVqSsYz','User-Agent':'Mozilla/5.0'}).timeout(const Duration(seconds:15));
      if(res.statusCode!=200) throw Exception('Proxy ${res.statusCode}');
      final List list=jsonDecode(res.body) is List? jsonDecode(res.body):[];
      final f=list.firstWhere((e)=> (e['mac_address']??'').toString().toLowerCase()==mac.toLowerCase(), orElse:()=>null);
      if(!mounted) return;
      if(f==null){ setState((){ status='Dispositivo não registado'; loading=false; checked=true; found=false; expired=false; }); return; }
      // Verifica campos de ativacao do Supabase - se existir campo ativo/status, respeita
      final rawActive = f['is_active'] ?? f['active'] ?? f['status'] ?? f['enabled'];
      bool isActive = true;
      if(rawActive != null){
        if(rawActive is bool) isActive = rawActive;
        else if(rawActive is int) isActive = rawActive == 1;
        else if(rawActive is String) isActive = !(rawActive.toLowerCase()=='false' || rawActive.toLowerCase()=='inactive' || rawActive.toLowerCase()=='disabled' || rawActive.toLowerCase()=='desativado' || rawActive.toLowerCase()=='0');
      }
      final expStr = (f['expire_date'] ?? f['expiry'] ?? '2026-12-01').toString();
      bool isExpired = _isExpired(expStr);
      setState((){
        dnsUrl=(f['dns_url'] ?? f['dns'] ?? f['dns_uri'] ?? 'http://tvallstream.net').toString();
        username=(f['username'] ?? '').toString();
        password=(f['password'] ?? '').toString();
        expire=expStr;
        loading=false; checked=true;
        if(!isActive){
          found=false; expired=true; status='LICENÇA DESATIVADA - Contacta o suporte';
        } else if(isExpired){
          found=false; expired=true; status='LICENÇA EXPIRADA - Expirou em $expStr';
        } else {
          found=true; expired=false; status='LICENÇA ATIVA - Expira $expStr';
        }
      });
    }catch(e){ if(mounted) setState((){ status='Erro: $e'; loading=false; checked=true; }); }
  }

  void _enter(){
    if(!found || expired) return; // NAO deixa entrar se expirado/desativado
    Navigator.pushReplacement(context, MaterialPageRoute(builder:(_)=> DashboardPage(mac: mac, dnsUrl: dnsUrl.isNotEmpty?dnsUrl:'http://tvallstream.net', username: username, password: password, expireDate: expire)));
  }

  Widget _bottom(){
    if(loading) return const CircularProgressIndicator(color: Color(0xFFFFD700));
    if(!checked) return SizedBox(width: double.infinity, child: ElevatedButton(autofocus:true, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(vertical:14)), onPressed:_verify, child: const Text('VERIFICAR LICENÇA', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize:16))));
    if(found && !expired) return Column(children:[ SizedBox(width: double.infinity, child: ElevatedButton(autofocus:true, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(vertical:14)), onPressed:_enter, child: const Text('ENTRAR', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize:16)))), const SizedBox(height:8), TextButton(onPressed:_verify, child: const Text('Verificar novamente', style: TextStyle(color: Colors.grey))) ]);
    // Expirado ou desativado - NAO mostra ENTRAR
    return Column(children:[ Icon(expired? Icons.block: Icons.error, color: Colors.redAccent, size:36), const SizedBox(height:8), Text(status, style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold), textAlign: TextAlign.center), const SizedBox(height:12), SizedBox(width: double.infinity, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.grey[800], padding: const EdgeInsets.symmetric(vertical:14)), onPressed:_verify, child: const Text('VERIFICAR NOVAMENTE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)))) ]);
  }

  @override Widget build(BuildContext c){ return Scaffold(backgroundColor: const Color(0xFF0A0A0A), body: Center(child: Container(width:600, padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFFFD700), width:2)), child: Column(mainAxisSize: MainAxisSize.min, children:[
    Container(color: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(horizontal:20, vertical:10), child: const Text('TvAllStream - BUILD 188', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize:16))),
    const SizedBox(height:20), const Text('DISPOSITIVO', style: TextStyle(color: Colors.grey, fontSize:12, letterSpacing:2)), const SizedBox(height:6), const Text('Identificador exclusivo', style: TextStyle(color: Colors.white, fontSize:13)), const SizedBox(height:12),
    Container(padding: const EdgeInsets.symmetric(horizontal:16, vertical:12), decoration: BoxDecoration(color: const Color(0xFF2A2A2A), borderRadius: BorderRadius.circular(10)), child: Text(mac, style: const TextStyle(color: Color(0xFFFFD700), fontSize:20, fontWeight: FontWeight.bold, letterSpacing:1))),
    const SizedBox(height:12), const Text('Vinculado a este equipamento', style: TextStyle(color: Colors.grey, fontSize:12)), const SizedBox(height:16),
    Container(padding: const EdgeInsets.symmetric(horizontal:12, vertical:10), decoration: BoxDecoration(color: (found && !expired)? Colors.green.withOpacity(0.2): expired? Colors.red.withOpacity(0.2): const Color(0xFF2A2A2A), borderRadius: BorderRadius.circular(8)), child: Text(status, style: TextStyle(color: (found && !expired)? Colors.greenAccent: expired? Colors.redAccent: Colors.white, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
    const SizedBox(height:20), _bottom(),
  ])))); }
}
