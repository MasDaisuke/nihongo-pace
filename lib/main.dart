import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/database/db_helper.dart';
import 'core/database/seed_data.dart';
import 'features/dashboard/dashboard_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Fase 1: Inisialisasi SQLite & seed materi awal N5-N1
  await DbHelper.instance.database;
  await SeedDataLoader.seedIfEmpty();

  // TODO (Fase 3-4): Inisialisasi NotificationService dan WorkManager
  runApp(const ProviderScope(child: NihongoPaceApp()));
}

class NihongoPaceApp extends StatelessWidget {
  const NihongoPaceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NihongoPace',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF121316),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE06351),
          brightness: Brightness.dark,
        ),
      ),
      home: const DashboardScreen(),
    );
  }
}
