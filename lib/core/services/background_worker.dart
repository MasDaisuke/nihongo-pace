import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../database/db_helper.dart';
import '../database/seed_data.dart';
import 'wallpaper_service.dart';

const String wallpaperUpdateTaskName = 'com.nihongopace.updateLockScreenWallpaper';
const String wallpaperPeriodicUniqueName =
    'com.nihongopace.periodicLockScreenWallpaper';

/// Entry point background isolate yang dipanggil Android WorkManager secara berkala.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();

    if (taskName == wallpaperUpdateTaskName ||
        taskName == Workmanager.iOSBackgroundTask) {
      try {
        await DbHelper.instance.database;
        await SeedDataLoader.seedIfEmpty();

        final settings = await WallpaperService.loadSettings();
        if (!settings.autoUpdateEnabled) {
          return true;
        }

        final result = await WallpaperService.generateAndApplyWallpaper(
          settings: settings,
        );
        return result.success;
      } catch (e) {
        debugPrint('BackgroundWorker gagal memperbarui wallpaper: $e');
        return false;
      }
    }

    return true;
  });
}

class BackgroundWorker {
  static bool _initialized = false;

  /// Menginisialisasi WorkManager dan menyinkronkan jadwal periodik dari preferensi tersimpan.
  static Future<void> initAndSync() async {
    if (!_initialized) {
      try {
        await Workmanager().initialize(
          callbackDispatcher,
          isInDebugMode: kDebugMode,
        );
        _initialized = true;
      } catch (e) {
        debugPrint('WorkManager init skipped/failed on this platform: $e');
        return;
      }
    }

    final settings = await WallpaperService.loadSettings();
    await syncSchedule(settings);
  }

  /// Mendaftarkan atau membatalkan periodic task WorkManager sesuai interval (1, 3, 6, 12, 24 jam).
  static Future<void> syncSchedule(WallpaperSettings settings) async {
    if (!_initialized) return;

    try {
      if (!settings.autoUpdateEnabled) {
        await Workmanager().cancelByUniqueName(wallpaperPeriodicUniqueName);
        return;
      }

      final hours = WallpaperSettings.intervalOptions.contains(settings.intervalHours)
          ? settings.intervalHours
          : 6;

      await Workmanager().registerPeriodicTask(
        wallpaperPeriodicUniqueName,
        wallpaperUpdateTaskName,
        frequency: Duration(hours: hours),
        initialDelay: Duration(hours: hours),
        existingWorkPolicy: ExistingWorkPolicy.replace,
        constraints: Constraints(
          networkType: NetworkType.not_required,
          requiresBatteryNotLow: false,
          requiresCharging: false,
          requiresStorageNotLow: false,
        ),
        backoffPolicy: BackoffPolicy.exponential,
        backoffPolicyDelay: const Duration(minutes: 15),
      );
    } catch (e) {
      debugPrint('WorkManager syncSchedule error: $e');
    }
  }

  /// Memicu pembaruan satu kali di background (berguna untuk pengujian cepat di perangkat fisik).
  static Future<void> runOneOffNow() async {
    if (!_initialized) return;
    try {
      await Workmanager().registerOneOffTask(
        '${wallpaperPeriodicUniqueName}.oneoff.${DateTime.now().millisecondsSinceEpoch}',
        wallpaperUpdateTaskName,
        existingWorkPolicy: ExistingWorkPolicy.replace,
        constraints: Constraints(networkType: NetworkType.not_required),
      );
    } catch (e) {
      debugPrint('WorkManager runOneOffNow error: $e');
    }
  }
}
