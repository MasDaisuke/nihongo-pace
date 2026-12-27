# Panduan Setup Platform Android (Fase 1)

Saat Flutter SDK sudah terpasang di lingkungan lokal, jalankan langkah berikut dari root proyek `nihongopace`:

## 1. Generate Folder Platform Android
```bash
flutter create --platforms=android --org com.nihongopace .
flutter pub get
```

## 2. Sesuaikan `android/app/build.gradle` (atau `build.gradle.kts`)
Pastikan versi SDK dan desugaring (wajib untuk `flutter_local_notifications` v17+) diatur:
- `applicationId = "com.nihongopace.app"`
- `minSdk = 24`
- `targetSdk = 34` (atau lebih baru)
- Aktifkan `coreLibraryDesugaringEnabled = true` di `compileOptions` dan tambahkan dependensi:
  `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")`

## 3. Salin Template Native dari `android_templates/`
1. Salin seluruh `<uses-permission>` dari `android_templates/AndroidManifest_permissions.xml` ke dalam tag `<manifest>`, dan salin kedua `<receiver>` (`ScheduledNotificationReceiver` & `ScheduledNotificationBootReceiver`) ke dalam tag `<application>` pada `android/app/src/main/AndroidManifest.xml`.
2. Ganti isi `android/app/src/main/kotlin/com/nihongopace/app/MainActivity.kt` dengan `android_templates/MainActivity.kt` agar `MethodChannel("com.nihongopace/wallpaper")` aktif.

## 4. Verifikasi
```bash
flutter analyze
flutter test
```
