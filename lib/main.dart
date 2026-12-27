import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/database/db_helper.dart';
import 'core/database/seed_data.dart';
import 'core/providers/app_providers.dart';
import 'core/services/background_worker.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/shell/main_shell.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Render frame pertama seketika (tanpa memblokir main() oleh seeding JSON/timezone/izin)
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
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      home: const _AppBootstrap(),
    );
  }
}

/// Menyiapkan database lokal di background isolate agar layar tidak pernah freeze saat cold start.
class _AppBootstrap extends ConsumerStatefulWidget {
  const _AppBootstrap();

  @override
  ConsumerState<_AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends ConsumerState<_AppBootstrap> {
  bool _ready = false;
  final String _status = 'Menyiapkan materi JLPT N5–N1...';

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      await DbHelper.instance.database;
      await SeedDataLoader.seedIfEmpty();
    } catch (e) {
      debugPrint('Bootstrap DB error: $e');
    }

    if (!mounted) return;
    setState(() => _ready = true);

    // Jalankan inisialisasi notifikasi & WorkManager secara non-blocking setelah UI tampil
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.init(
        onOpenLearning: () {
          ref.read(activeTabProvider.notifier).state = 1;
        },
      );
      BackgroundWorker.initAndSync();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) {
      return const MainShell();
    }

    final c = AppColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '日',
                style: TextStyle(
                  fontSize: 64,
                  fontWeight: FontWeight.w200,
                  color: c.text,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'NihongoPace',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: c.text,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _status,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 140,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    minHeight: 4,
                    backgroundColor: c.surface2,
                    valueColor: AlwaysStoppedAnimation<Color>(c.accent),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
