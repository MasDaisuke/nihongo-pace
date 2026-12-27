import 'package:flutter/material.dart';

class ReminderScreen extends StatelessWidget {
  const ReminderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengingat Harian')),
      body: const Center(
        child: Text('Fase 3: Pengaturan Jam Pengingat Belajar Harian'),
      ),
    );
  }
}
