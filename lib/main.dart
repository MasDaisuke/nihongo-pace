import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/database/db_helper.dart';
import 'core/database/seed_data.dart';
import 'core/services/notification_service.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/learning/learning_screen.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Fase 1: Inisialisasi SQLite & seed materi penuh N5-N1
  await DbHelper.instance.database;
  await SeedDataLoader.seedIfEmpty();

  // Fase 3: Inisialisasi Pengingat Harian + tombol cepat ke sesi belajar
  await NotificationService.init(
    onOpenLearning: () {
      appNavigatorKey.currentState?.push(
        MaterialPageRoute(builder: (_) => const LearningScreen()),
      );
    },
  );

  // TODO (Fase 4): Inisialisasi WorkManager untuk auto-update lock screen wallpaper
  runApp(const ProviderScope(child: NihongoPaceApp()));
}

class NihongoPaceApp extends StatelessWidget {
  const NihongoPaceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: appNavigatorKey,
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
