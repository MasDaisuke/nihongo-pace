import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/database/db_helper.dart';
import 'core/database/seed_data.dart';
import 'core/providers/app_providers.dart';
import 'core/services/background_worker.dart';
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

  // Fase 4: Inisialisasi WorkManager untuk auto-update lock screen wallpaper
  await BackgroundWorker.initAndSync();

  runApp(const ProviderScope(child: NihongoPaceApp()));
}

class NihongoPaceApp extends ConsumerWidget {
  const NihongoPaceApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(appThemeModeProvider);

    return MaterialApp(
      navigatorKey: appNavigatorKey,
      title: 'NihongoPace',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: ThemeData.light(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFFF5F6F8),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE06351),
          brightness: Brightness.light,
        ),
        iconTheme: const IconThemeData(color: Color(0xFF111317)),
      ),
      darkTheme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF121316),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE06351),
          brightness: Brightness.dark,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      home: const DashboardScreen(),
    );
  }
}
