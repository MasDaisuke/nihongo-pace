import 'package:flutter/material.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NihongoPace')),
      body: const Center(
        child: Text(
          'Fase 2: Bangun Dashboard (Streak, XP, Level N5-N1, & Navigasi)',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
