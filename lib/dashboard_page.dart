import 'package:flutter/material.dart';

class DashboardPage extends StatelessWidget {
  final dynamic account;
  final String macAddress;
  const DashboardPage({super.key, this.account, required this.macAddress});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Dashboard - $macAddress')),
      body: const Center(child: Text('TvAllStream Dashboard OK')),
    );
  }
}
