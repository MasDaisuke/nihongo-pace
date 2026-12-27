import 'package:flutter/material.dart';

class WallpaperConfigScreen extends StatelessWidget {
  const WallpaperConfigScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Layar Kunci Kanji')),
      body: const Center(
        child: Text(
          'Fase 4: Preview Lock Screen & Pengaturan (Interval, Jenis Bacaan, Aksara Kana)',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
