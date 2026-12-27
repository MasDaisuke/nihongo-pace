package com.nihongopace.nihongopace

import android.app.WallpaperManager
import android.graphics.BitmapFactory
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.nihongopace/wallpaper"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "setLockScreenWallpaper") {
                val imagePath = call.argument<String>("imagePath")
                if (imagePath == null) {
                    result.error("INVALID_ARGUMENT", "imagePath tidak boleh kosong", null)
                    return@setMethodCallHandler
                }
                try {
                    val file = File(imagePath)
                    if (!file.exists()) {
                        result.error("FILE_NOT_FOUND", "File gambar tidak ditemukan: $imagePath", null)
                        return@setMethodCallHandler
                    }
                    val bitmap = BitmapFactory.decodeFile(file.absolutePath)
                    if (bitmap == null) {
                        result.error("DECODE_ERROR", "Gagal membaca gambar PNG: $imagePath", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val wallpaperManager = WallpaperManager.getInstance(applicationContext)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                            wallpaperManager.setBitmap(bitmap, null, true, WallpaperManager.FLAG_LOCK)
                            result.success(true)
                        } else {
                            result.error("UNSUPPORTED_OS", "Membutuhkan Android 7.0 (API 24) atau lebih baru", null)
                        }
                    } finally {
                        bitmap.recycle()
                    }
                } catch (e: Exception) {
                    result.error("WALLPAPER_ERROR", e.localizedMessage, null)
                }
            } else {
                result.notImplemented()
            }
        }
    }
}
