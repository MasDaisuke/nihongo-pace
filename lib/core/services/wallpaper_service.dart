import 'package:flutter/services.dart';

// TODO (Fase 4): Implementasikan renderer Canvas (dart:ui) untuk menggambar
// kartu Kanji monokrom hitam-putih dengan tipografi Kanji light (FontWeight.w300)
// di safe zone atas-tengah (Y = 40% hingga 62%, di bawah jam horizontal)
// lalu simpan ke PNG dan kirim path file PNG ke native Kotlin via MethodChannel.

class WallpaperService {
  static const MethodChannel _channel = MethodChannel('com.nihongopace/wallpaper');

  /// Safe zone vertikal di bawah jam horizontal lock screen (Y = 40% - 62%).
  static const double safeZoneTopRatio = 0.40;
  static const double safeZoneBottomRatio = 0.62;

  /// Gaya visual lock screen: monokrom hitam-putih dengan Kanji light (non-bold).
  static const bool monochromeOnly = true;
  static const int kanjiFontWeightValue = 300; // FontWeight.w300 (Light)

  static Future<bool> setLockScreenWallpaper(String imagePath) async {
    final result = await _channel.invokeMethod<bool>(
      'setLockScreenWallpaper',
      {'imagePath': imagePath},
    );
    return result ?? false;
  }
}
