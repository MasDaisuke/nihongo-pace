package com.nihongopace.nihongopace

import android.app.WallpaperManager
import android.content.ContentValues
import android.content.Intent
import android.graphics.BitmapFactory
import android.graphics.Rect
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.util.DisplayMetrics
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.nihongopace/wallpaper"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getRealDisplayMetrics" -> {
                    try {
                        val width: Int
                        val height: Int
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            val bounds = windowManager.currentWindowMetrics.bounds
                            width = bounds.width()
                            height = bounds.height()
                        } else {
                            val metrics = DisplayMetrics()
                            @Suppress("DEPRECATION")
                            windowManager.defaultDisplay.getRealMetrics(metrics)
                            width = metrics.widthPixels
                            height = metrics.heightPixels
                        }
                        result.success(mapOf("width" to width, "height" to height))
                    } catch (e: Exception) {
                        result.error("METRICS_ERROR", e.localizedMessage, null)
                    }
                }

                "setLockScreenWallpaper" -> {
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
                            val cropHint = Rect(0, 0, bitmap.width, bitmap.height)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                                wallpaperManager.setBitmap(
                                    bitmap,
                                    cropHint,
                                    true,
                                    WallpaperManager.FLAG_LOCK
                                )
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
                }

                "openSystemWallpaperPicker" -> {
                    val imagePath = call.argument<String>("imagePath")
                    if (imagePath == null) {
                        result.error("INVALID_ARGUMENT", "imagePath tidak boleh kosong", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val sourceFile = File(imagePath)
                        if (!sourceFile.exists()) {
                            result.error("FILE_NOT_FOUND", "File gambar tidak ditemukan: $imagePath", null)
                            return@setMethodCallHandler
                        }

                        // Simpan ke MediaStore (Pictures/NihongoPace) agar Xiaomi MIUI / HyperOS
                        // dapat membuka langsung lewat pemilih wallpaper sistem tanpa izin storage tambahan
                        val resolver = applicationContext.contentResolver
                        val values = ContentValues().apply {
                            put(MediaStore.Images.Media.DISPLAY_NAME, "nihongopace_lockscreen_${System.currentTimeMillis()}.png")
                            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/NihongoPace")
                            }
                        }
                        val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                        if (uri == null) {
                            result.error("MEDIASTORE_ERROR", "Gagal menyimpan wallpaper ke Galeri", null)
                            return@setMethodCallHandler
                        }

                        resolver.openOutputStream(uri)?.use { out ->
                            FileInputStream(sourceFile).use { input ->
                                input.copyTo(out)
                            }
                        }

                        val wallpaperManager = WallpaperManager.getInstance(applicationContext)
                        val intent = try {
                            wallpaperManager.getCropAndSetWallpaperIntent(uri)
                        } catch (_: Exception) {
                            Intent(Intent.ACTION_ATTACH_DATA).apply {
                                addCategory(Intent.CATEGORY_DEFAULT)
                                setDataAndType(uri, "image/png")
                                putExtra("mimeType", "image/png")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                        }
                        startActivity(Intent.createChooser(intent, "Terapkan ke Layar Kunci"))
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SYSTEM_PICKER_ERROR", e.localizedMessage, null)
                    }
                }

                else -> result.notImplemented()
            }
        }
    }
}
