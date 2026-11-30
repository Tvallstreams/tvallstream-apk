// welcome_page.dart BUILD 171 - GREEN
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard_page.dart';

class WelcomePage extends StatefulWidget { const WelcomePage({super.key}); @override State<WelcomePage> createState() => _WPage(); }
class _WPage extends State<WelcomePage> {
  String status = 'A verificar licença...'; String mac = 'c8:fb:df:6b:2f:fa:17:a4'; bool loading = true;
  @override void initState(){ super.initState(); _check(); }
  Future<void> _check() async {
    try{
      final prefs = await SharedPreferences.getInstance();
      String? s = prefs.getString('fixed_mac_address');
      if(s==null){ s='c8:fb:df:6b:2f:fa:17:a4'; await prefs.setString('fixed_mac_address', s); }
      if(!mounted) return;
      setState((){ mac=s!; status='MAC $s - Supabase...'; });
      final res = await http.get(Uri.parse('https://tvallstream-proxy.abiliorr.workers.dev/db/rest/v1/mac_users?select=*'), headers:{'apikey':'sb_publishable_Q5JTnbrCs-dRi4PzrCHohA_wHVqSsYz','Authorization':'Bearer sb_publishable_Q5JTnbrCs-dRi4PzrCHohA_wHVqSsYz'}).timeout(const Duration(seconds:15));
      final List list = jsonDecode(res.body) is List ? jsonDecode(res.body) : [];
      final found = list.firstWhere((e)=> (e['mac_address']??'').toString().toLowerCase()==s!.toLowerCase(), orElse:()=>null);
      if(found==null){ setState((){ status='Dispositivo não registado: $s'; loading=false; }); return; }
      if(!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder:(_)=> DashboardPage(mac: s, dnsUrl: (found['dns_url']??'http://tvallstream.net').toString(), username: (found['username']??'appteste').toString(), password: (found['password']??'ea2eac0aee').toString(), expireDate: (found['expire_date']??'2026-12-01').toString())));
    }catch(e){ if(mounted) setState((){ status='Erro: $e'; loading=false; }); }
  }
  @override Widget build(BuildContext c){ return Scaffold(backgroundColor: const Color(0xFF0A0A0A), body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[ Container(color: const Color(0xFFFFD700), padding: const EdgeInsets.all(12), child: const Text('TvAllStream BUILD 171', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold))), const SizedBox(height:20), Text(status, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center), const SizedBox(height:20), if(loading) const CircularProgressIndicator(color: Color(0xFFFFD700)) else ElevatedButton(onPressed:_check, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700)), child: const Text('VERIFICAR LICENÇA', style: TextStyle(color: Colors.black))) ]))); }
}
