import 'package:flutter/services.dart';

// TODO (Fase 4): Implementasikan renderer Canvas (dart:ui) untuk menggambar
// kartu Kanji di safe zone (Y = 55% hingga 78% tinggi layar) lalu simpan ke PNG
// dan kirim path file PNG ke native Kotlin via MethodChannel.

class WallpaperService {
  static const MethodChannel _channel = MethodChannel('com.nihongopace/wallpaper');

  /// Safe zone vertikal agar kartu Kanji tidak tertutup jam vertikal besar di lock screen.
  static const double safeZoneTopRatio = 0.55;
  static const double safeZoneBottomRatio = 0.78;

  static Future<bool> setLockScreenWallpaper(String imagePath) async {
    final result = await _channel.invokeMethod<bool>(
      'setLockScreenWallpaper',
      {'imagePath': imagePath},
    );
    return result ?? false;
  }
}
