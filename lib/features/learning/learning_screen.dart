import 'package:flutter/material.dart';

class LearningScreen extends StatelessWidget {
  const LearningScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sesi Belajar')),
      body: const Center(
        child: Text('Fase 2: Flashcard & Kuis Gamifikasi (Kanji & Bunpou)'),
      ),
    );
  }
}
