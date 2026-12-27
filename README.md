![NihongoPace Cover](assets/branding/nihongopace_cover.png)

# NihongoPace — Self-Paced Japanese Learning & Lock Screen Kanji App

## 1. Tujuan Proyek
Membangun aplikasi mobile Android gratis dan *offline-first* untuk belajar Bahasa Jepang secara mandiri (*self-learn pace*) dari level JLPT N5 hingga N1, dilengkapi pengingat harian, gamifikasi (Kanji & Pola Kalimat), serta fitur *dynamic lock screen wallpaper* yang diperbarui secara berkala.

## 2. Tech Stack & Dependencies
- **Framework:** Flutter (Dart) - Target Android (`minSdkVersion 24`, `targetSdkVersion 34+`)
- **State Management:** Riverpod (`flutter_riverpod`) atau Provider
- **Local Database:** `sqflite` + `path` (menyimpan progress SRS, streak, XP, dan materi N5-N1)
- **Preferences:** `shared_preferences` (menyimpan jam pengingat, interval wallpaper, jenis bacaan Kun'yomi/On'yomi, dan aksara Hiragana/Katakana)
- **Notifications:** `flutter_local_notifications` + `timezone`
- **Background Worker:** `workmanager` (Android WorkManager)
- **Wallpaper Engine:** Custom Kotlin `MethodChannel` (`com.nihongopace/wallpaper`) menggunakan `android.app.WallpaperManager` (`FLAG_LOCK`) + Dart `dart:ui` (`PictureRecorder` & `Canvas`) untuk merender kartu Kanji ke file PNG di background.

## 3. Fitur Utama & Spesifikasi

### A. Pengingat Pembelajaran Harian
- Pengguna dapat mengatur minimal 1 jadwal pengingat per hari (format 24 jam).
- Menggunakan `zonedSchedule` agar notifikasi tetap muncul meski aplikasi ditutup.
- Opsi tombol cepat di notifikasi untuk langsung membuka sesi belajar harian.

### B. Pembelajaran Gamifikasi (N5 - N1)
- **Materi Terstruktur:** Terbagi per level (N5, N4, N3, N2, N1) dengan dua jalur utama:
  1. **Kanji:** Karakter, arti (ID), Kun'yomi, On'yomi, dan contoh kosakata.
  2. **Pola Kalimat (Bunpou):** Struktur rumus, penjelasan singkat, dan contoh kalimat.
- **Self-Learn Pace (SRS - Spaced Repetition System):** Menggunakan algoritma SM-2 sederhana (`interval`, `ease_factor`, `next_review_date`) sehingga materi yang sering salah akan lebih sering muncul.
- **Elemen Gamifikasi:**
  - Sistem XP per kuis selesai.
  - Daily Streak counter.
  - Mode Kuis: Tebak Arti, Tebak Bacaan (Hiragana/Katakana), dan Susun Pola Kalimat (*fill-in-the-blank*).

### C. Dynamic Lock Screen Wallpaper
- **Pengaturan Tampilan:**
  - Interval pembaruan: Setiap 1 jam, 3 jam, 6 jam, 12 jam, atau 24 jam.
  - Jenis bacaan: Kun'yomi, On'yomi, atau Keduanya.
  - Aksara kana: Hiragana atau Katakana (disertai romaji, contoh `yama ・ やま`).
  - Tema warna: **Monokrom Hitam-Putih** (Hitam Pekat teks putih / Putih Bersih teks hitam), gaya **borderless / floating typography** tanpa kotak kartu, dan tipografi Kanji **Light (`FontWeight.w300`)**, tanpa bold.
- **Layout Rendering (`Canvas`):**
  - Resolusi menyesuaikan ukuran layar perangkat (`MediaQuery` disimpan ke `SharedPreferences`).
  - **Safe Zone:** Blok Kanji digambar tepat di bawah jam horizontal lock screen di koordinat **Y = 28% hingga 39%** tinggi layar.
  - Isi Blok (Floating, tanpa border/box): Karakter Kanji besar bergaya *light* di kiri; di kanan tersusun 3 baris ringkas: (1) Romaji ・ Kana, (2) Arti, dan (3) Contoh kata ・ Arti contoh.

## 4. Roadmap Eksekusi (Instruksi untuk AI Agent / Antigravity)

### Fase 1: Setup Proyek & Database Lokal
1. Jalankan `flutter create .` jika folder platform belum lengkap, lalu sesuaikan `pubspec.yaml` dan `minSdk = 24`.
2. Lengkapi `lib/core/database/db_helper.dart` dan `seed_data.dart` untuk memuat `assets/data/kanji_sample.json` dan `assets/data/grammar_sample.json` ke SQLite saat pertama kali aplikasi dibuka.

### Fase 2: Engine Gamifikasi & SRS
1. Hubungkan `lib/core/utils/srs_algorithm.dart` dengan tabel `user_progress` di SQLite.
2. Bangun UI Dashboard (`lib/features/dashboard/dashboard_screen.dart`) dengan Level Selector (N5–N1), Streak, dan XP bar.
3. Bangun halaman sesi belajar (`lib/features/learning/learning_screen.dart`) berisi Flashcard & Kuis Pilihan Ganda / Susun Kalimat.

### Fase 3: Pengingat Harian
1. Pastikan izin `POST_NOTIFICATIONS` dan `SCHEDULE_EXACT_ALARM` aktif di `AndroidManifest.xml`.
2. Implementasikan `lib/core/services/notification_service.dart` dan UI pemilih jam di `lib/features/reminder/reminder_screen.dart`.

### Fase 4: Generator & Auto-Updater Lock Screen Wallpaper
1. Pastikan `MainActivity.kt` sudah terdaftar dengan `MethodChannel("com.nihongopace/wallpaper")`.
2. Implementasikan fungsi renderer `Canvas` di `lib/core/services/wallpaper_service.dart` untuk menggambar kartu Kanji di *safe zone* (Y: 55%–78%).
3. Hubungkan `lib/core/services/background_worker.dart` dengan `workmanager` agar wallpaper otomatis berganti sesuai interval pilihan pengguna.
4. Bangun halaman Preview & Pengaturan Wallpaper di `lib/features/wallpaper_config/wallpaper_config_screen.dart`.

### Fase 5: Polishing & Build APK
1. Uji coba di perangkat fisik Android (khususnya background worker dan lock screen wallpaper).
2. Build release APK dengan `flutter build apk --release --split-per-abi`.
