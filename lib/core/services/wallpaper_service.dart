import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/kanji_model.dart';
import '../database/db_helper.dart';

enum WallpaperContentMode {
  both('both', 'Kanji & Kotoba'),
  kanji('kanji', 'Kanji'),
  kotoba('kotoba', 'Kotoba');

  const WallpaperContentMode(this.key, this.label);
  final String key;
  final String label;

  static WallpaperContentMode fromKey(String? key) {
    return WallpaperContentMode.values.firstWhere(
      (e) => e.key == key,
      orElse: () => WallpaperContentMode.both,
    );
  }
}

enum WallpaperReadingType {
  kunyomi('kunyomi', "Kun'yomi"),
  onyomi('onyomi', "On'yomi"),
  both('both', 'Keduanya');

  const WallpaperReadingType(this.key, this.label);
  final String key;
  final String label;

  static WallpaperReadingType fromKey(String? key) {
    return WallpaperReadingType.values.firstWhere(
      (e) => e.key == key,
      orElse: () => WallpaperReadingType.kunyomi,
    );
  }
}

enum WallpaperKanaScript {
  hiragana('hiragana', 'Hiragana'),
  katakana('katakana', 'Katakana');

  const WallpaperKanaScript(this.key, this.label);
  final String key;
  final String label;

  static WallpaperKanaScript fromKey(String? key) {
    return WallpaperKanaScript.values.firstWhere(
      (e) => e.key == key,
      orElse: () => WallpaperKanaScript.hiragana,
    );
  }
}

enum WallpaperTheme {
  dark('dark', 'Hitam Pekat'),
  light('light', 'Putih Bersih');

  const WallpaperTheme(this.key, this.label);
  final String key;
  final String label;

  Color get backgroundColor =>
      this == WallpaperTheme.dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);

  Color get primaryTextColor =>
      this == WallpaperTheme.dark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);

  Color get secondaryTextColor => this == WallpaperTheme.dark
      ? const Color(0xC7FFFFFF) // ~78% putih
      : const Color(0xC7000000); // ~78% hitam

  Color get tertiaryTextColor => this == WallpaperTheme.dark
      ? const Color(0x94FFFFFF) // ~58% putih
      : const Color(0x94000000); // ~58% hitam

  static WallpaperTheme fromKey(String? key) {
    return WallpaperTheme.values.firstWhere(
      (e) => e.key == key,
      orElse: () => WallpaperTheme.dark,
    );
  }
}

class WallpaperSettings {
  static const List<int> intervalOptions = [1, 3, 6, 12, 24];
  static const List<String> levelOptions = ['ALL', 'N5', 'N4', 'N3', 'N2', 'N1'];

  final bool autoUpdateEnabled;
  final int intervalHours;
  final String levelFilter;
  final WallpaperContentMode contentMode;
  final WallpaperReadingType readingType;
  final WallpaperKanaScript kanaScript;
  final WallpaperTheme theme;
  final int screenWidthPx;
  final int screenHeightPx;
  final double safeZoneTopRatio;
  final int? lastKanjiId;
  final DateTime? lastUpdatedAt;

  const WallpaperSettings({
    this.autoUpdateEnabled = true,
    this.intervalHours = 6,
    this.levelFilter = 'N5',
    this.contentMode = WallpaperContentMode.both,
    this.readingType = WallpaperReadingType.kunyomi,
    this.kanaScript = WallpaperKanaScript.hiragana,
    this.theme = WallpaperTheme.dark,
    this.screenWidthPx = 1080,
    this.screenHeightPx = 2400,
    this.safeZoneTopRatio = 0.36,
    this.lastKanjiId,
    this.lastUpdatedAt,
  });

  double get safeZoneBottomRatio => (safeZoneTopRatio + 0.11).clamp(0.35, 0.78);

  WallpaperSettings copyWith({
    bool? autoUpdateEnabled,
    int? intervalHours,
    String? levelFilter,
    WallpaperContentMode? contentMode,
    WallpaperReadingType? readingType,
    WallpaperKanaScript? kanaScript,
    WallpaperTheme? theme,
    int? screenWidthPx,
    int? screenHeightPx,
    double? safeZoneTopRatio,
    int? lastKanjiId,
    DateTime? lastUpdatedAt,
  }) {
    return WallpaperSettings(
      autoUpdateEnabled: autoUpdateEnabled ?? this.autoUpdateEnabled,
      intervalHours: intervalHours ?? this.intervalHours,
      levelFilter: levelFilter ?? this.levelFilter,
      contentMode: contentMode ?? this.contentMode,
      readingType: readingType ?? this.readingType,
      kanaScript: kanaScript ?? this.kanaScript,
      theme: theme ?? this.theme,
      screenWidthPx: screenWidthPx ?? this.screenWidthPx,
      screenHeightPx: screenHeightPx ?? this.screenHeightPx,
      safeZoneTopRatio: safeZoneTopRatio ?? this.safeZoneTopRatio,
      lastKanjiId: lastKanjiId ?? this.lastKanjiId,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
    );
  }
}

class WallpaperApplyResult {
  final bool success;
  final KanjiModel? kanji;
  final String? imagePath;
  final String message;

  const WallpaperApplyResult({
    required this.success,
    required this.message,
    this.kanji,
    this.imagePath,
  });
}

class WallpaperService {
  static const MethodChannel _channel = MethodChannel('com.nihongopace/wallpaper');

  /// Safe zone vertikal tepat di bawah jam horizontal lock screen (Y = 28% - 39%).
  static const double safeZoneTopRatio = 0.28;
  static const double safeZoneBottomRatio = 0.39;

  /// Gaya visual lock screen:
  /// - Monokrom hitam-putih (Hitam pekat teks putih / Putih bersih teks hitam)
  /// - Borderless / floating typography (tanpa kotak kartu atau box belakang Kanji)
  /// - Kanji menggunakan bobot Light (FontWeight.w300), tidak bold
  static const bool monochromeOnly = true;
  static const bool borderlessLayout = true;
  static const int kanjiFontWeightValue = 300; // FontWeight.w300 (Light)

  // SharedPreferences keys
  static const String _kAutoUpdateEnabled = 'wallpaper_auto_update_enabled';
  static const String _kIntervalHours = 'wallpaper_interval_hours';
  static const String _kLevelFilter = 'wallpaper_level_filter';
  static const String _kContentMode = 'wallpaper_content_mode';
  static const String _kReadingType = 'wallpaper_reading_type';
  static const String _kKanaScript = 'wallpaper_kana_script';
  static const String _kTheme = 'wallpaper_theme';
  static const String _kScreenWidthPx = 'wallpaper_screen_width_px';
  static const String _kScreenHeightPx = 'wallpaper_screen_height_px';
  static const String _kSafeZoneTopRatio = 'wallpaper_safe_zone_top_ratio';
  static const String _kLastKanjiId = 'wallpaper_last_kanji_id';
  static const String _kLastUpdatedAt = 'wallpaper_last_updated_at';

  static const String _outputFileName = 'nihongopace_lockscreen.png';

  // -------------------------
  // SETTINGS PERSISTENCE
  // -------------------------

  static Future<WallpaperSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final rawInterval = prefs.getInt(_kIntervalHours) ?? 6;
    final interval = WallpaperSettings.intervalOptions.contains(rawInterval)
        ? rawInterval
        : 6;
    final rawLevel = prefs.getString(_kLevelFilter) ?? 'N5';
    final level = WallpaperSettings.levelOptions.contains(rawLevel)
        ? rawLevel
        : 'N5';
    final updatedIso = prefs.getString(_kLastUpdatedAt);

    return WallpaperSettings(
      autoUpdateEnabled: prefs.getBool(_kAutoUpdateEnabled) ?? true,
      intervalHours: interval,
      levelFilter: level,
      contentMode: WallpaperContentMode.fromKey(prefs.getString(_kContentMode)),
      readingType: WallpaperReadingType.fromKey(prefs.getString(_kReadingType)),
      kanaScript: WallpaperKanaScript.fromKey(prefs.getString(_kKanaScript)),
      theme: WallpaperTheme.fromKey(prefs.getString(_kTheme)),
      screenWidthPx: (prefs.getInt(_kScreenWidthPx) ?? 1080).clamp(480, 2160),
      screenHeightPx: (prefs.getInt(_kScreenHeightPx) ?? 2400).clamp(800, 4096),
      safeZoneTopRatio:
          (prefs.getDouble(_kSafeZoneTopRatio) ?? 0.36).clamp(0.24, 0.62),
      lastKanjiId: prefs.getInt(_kLastKanjiId),
      lastUpdatedAt: updatedIso != null ? DateTime.tryParse(updatedIso) : null,
    );
  }

  static Future<void> saveSettings(WallpaperSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAutoUpdateEnabled, settings.autoUpdateEnabled);
    await prefs.setInt(_kIntervalHours, settings.intervalHours);
    await prefs.setString(_kLevelFilter, settings.levelFilter);
    await prefs.setString(_kContentMode, settings.contentMode.key);
    await prefs.setString(_kReadingType, settings.readingType.key);
    await prefs.setString(_kKanaScript, settings.kanaScript.key);
    await prefs.setString(_kTheme, settings.theme.key);
    await prefs.setInt(_kScreenWidthPx, settings.screenWidthPx);
    await prefs.setInt(_kScreenHeightPx, settings.screenHeightPx);
    await prefs.setDouble(_kSafeZoneTopRatio, settings.safeZoneTopRatio);
    if (settings.lastKanjiId != null) {
      await prefs.setInt(_kLastKanjiId, settings.lastKanjiId!);
    }
    if (settings.lastUpdatedAt != null) {
      await prefs.setString(
        _kLastUpdatedAt,
        settings.lastUpdatedAt!.toIso8601String(),
      );
    }
  }

  /// Menyimpan resolusi layar fisik perangkat dari MediaQuery ke SharedPreferences
  /// agar background worker dapat merender wallpaper tepat sesuai ukuran layar.
  static Future<void> saveScreenMetrics(int widthPx, int heightPx) async {
    if (widthPx < 360 || heightPx < 640) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kScreenWidthPx, widthPx.clamp(480, 2160));
    await prefs.setInt(_kScreenHeightPx, heightPx.clamp(800, 4096));
  }

  static Future<void> recordLastApplied(int kanjiId, DateTime updatedAt) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kLastKanjiId, kanjiId);
    await prefs.setString(_kLastUpdatedAt, updatedAt.toIso8601String());
  }

  // -------------------------
  // FORMATTING HELPERS
  // -------------------------

  static final RegExp _kanjiRegex = RegExp(r'[\u4E00-\u9FFF]');

  /// Mengembalikan true bila item memiliki kotoba contoh yang mengandung karakter Kanji.
  static bool hasKotobaWithKanji(KanjiModel kanji) {
    final w = kanji.exampleWord.trim();
    return w.isNotEmpty && w != '-' && _kanjiRegex.hasMatch(w);
  }

  /// Konversi Hiragana ke Katakana (dipakai untuk bacaan kotoba saat mode Katakana).
  static String hiraganaToKatakana(String input) {
    final codes = input.runes.map((r) {
      if (r >= 0x3041 && r <= 0x3096) return r + 0x60;
      return r;
    });
    return String.fromCharCodes(codes);
  }

  static String _firstCleanReading(String raw) {
    final parts = raw.split(RegExp(r'[・,、/\s]+'));
    for (final part in parts) {
      final cleaned = part.trim();
      if (cleaned.isNotEmpty && cleaned != '-' && cleaned != '—') {
        return cleaned;
      }
    }
    return '';
  }

  /// Baris 1: Romaji ・ Kana (contoh: `yama ・ やま` atau `yama ・ ヤマ`).
  static String buildReadingLine(KanjiModel kanji, WallpaperSettings settings) {
    final useKatakana = settings.kanaScript == WallpaperKanaScript.katakana;
    final kun = _firstCleanReading(
      useKatakana ? kanji.kunyomiKatakana : kanji.kunyomiHiragana,
    );
    final on = _firstCleanReading(
      useKatakana ? kanji.onyomiKatakana : kanji.onyomiHiragana,
    );

    String formatSingle(String kana) {
      final romaji = kanaToRomaji(kana);
      return '$romaji ・ $kana';
    }

    switch (settings.readingType) {
      case WallpaperReadingType.kunyomi:
        if (kun.isNotEmpty) return formatSingle(kun);
        if (on.isNotEmpty) return formatSingle(on);
        return 'JLPT ${kanji.level}';
      case WallpaperReadingType.onyomi:
        if (on.isNotEmpty) return formatSingle(on);
        if (kun.isNotEmpty) return formatSingle(kun);
        return 'JLPT ${kanji.level}';
      case WallpaperReadingType.both:
        if (kun.isNotEmpty && on.isNotEmpty) {
          return '${formatSingle(kun)}  /  ${formatSingle(on)}';
        }
        if (kun.isNotEmpty) return formatSingle(kun);
        if (on.isNotEmpty) return formatSingle(on);
        return 'JLPT ${kanji.level}';
    }
  }

  /// Baris 2: Arti Kanji (Bahasa Indonesia).
  static String buildMeaningLine(KanjiModel kanji) {
    final trimmed = kanji.meaning.trim();
    if (trimmed.isEmpty) return '-';
    return trimmed[0].toUpperCase() + trimmed.substring(1);
  }

  /// Baris 3: Contoh kata ・ Arti contoh (contoh: `富士山 ・ Gunung Fuji`).
  static String buildExampleLine(KanjiModel kanji) {
    final word = kanji.exampleWord.trim();
    final meaning = kanji.exampleMeaning.trim();
    final hasWord = word.isNotEmpty && word != '-';
    final hasMeaning = meaning.isNotEmpty && meaning != '-';

    if (hasWord && hasMeaning) {
      return '$word ・ $meaning';
    }
    if (hasWord) return word;
    if (hasMeaning) return meaning;
    return 'JLPT ${kanji.level}';
  }

  /// Judul utama (kiri): Kanji tunggal atau Kotoba ber-Kanji.
  static String buildPrimaryGlyph(
    KanjiModel kanji, {
    bool asKotoba = false,
  }) {
    if (asKotoba && hasKotobaWithKanji(kanji)) {
      return kanji.exampleWord.trim();
    }
    return kanji.character;
  }

  /// Baris 1 (kanan atas): Romaji ・ Kana (untuk Kanji atau Kotoba).
  static String buildDisplayReading(
    KanjiModel kanji,
    WallpaperSettings settings, {
    bool asKotoba = false,
  }) {
    if (asKotoba && hasKotobaWithKanji(kanji)) {
      final raw = _firstCleanReading(kanji.exampleReading);
      if (raw.isNotEmpty) {
        final displayKana = settings.kanaScript == WallpaperKanaScript.katakana
            ? hiraganaToKatakana(raw)
            : raw;
        return '${kanaToRomaji(raw)} ・ $displayKana';
      }
    }
    return buildReadingLine(kanji, settings);
  }

  /// Baris 2 (kanan tengah): Arti Kanji atau Arti Kotoba.
  static String buildDisplayMeaning(
    KanjiModel kanji, {
    bool asKotoba = false,
  }) {
    if (asKotoba && hasKotobaWithKanji(kanji)) {
      final m = kanji.exampleMeaning.trim();
      if (m.isNotEmpty && m != '-') {
        return m[0].toUpperCase() + m.substring(1);
      }
    }
    return buildMeaningLine(kanji);
  }

  /// Baris 3 (kanan bawah): Contoh kotoba (mode Kanji) atau Kanji penyusun (mode Kotoba).
  static String buildDisplaySubLine(
    KanjiModel kanji, {
    bool asKotoba = false,
  }) {
    if (asKotoba && hasKotobaWithKanji(kanji)) {
      return '${kanji.character} ・ ${kanji.meaning} • ${kanji.level}';
    }
    return buildExampleLine(kanji);
  }

  // -------------------------
  // CANVAS RENDERER (dart:ui)
  // -------------------------

  /// Merender wallpaper lock screen monokrom hitam-putih bergaya borderless/floating
  /// tepat di bawah jam horizontal (safe zone Y = 28% hingga 39%) ke byte PNG.
  static Future<Uint8List> renderKanjiWallpaperBytes({
    required KanjiModel kanji,
    required WallpaperSettings settings,
    bool asKotoba = false,
    int? widthPx,
    int? heightPx,
  }) async {
    final w = (widthPx ?? settings.screenWidthPx).clamp(480, 2160).toDouble();
    final h = (heightPx ?? settings.screenHeightPx).clamp(800, 4096).toDouble();
    final useKotoba = asKotoba && hasKotobaWithKanji(kanji);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, w, h));

    // 1. Latar belakang solid monokrom (Hitam Pekat / Putih Bersih)
    final bgPaint = Paint()..color = settings.theme.backgroundColor;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    // 2. Hitung safe zone vertikal sesuai preferensi perangkat (default 36% untuk Xiaomi/HyperOS & Android)
    final zoneTop = h * settings.safeZoneTopRatio;
    final zoneBottom = h * settings.safeZoneBottomRatio;
    final zoneHeight = zoneBottom - zoneTop;
    final zoneCenterY = zoneTop + (zoneHeight / 2);

    final horizontalMargin = w * 0.085;
    final maxBlockWidth = w - (horizontalMargin * 2);
    final gap = w * 0.044;

    // 3. Layout Kanji tunggal atau Kotoba ber-Kanji bergaya Light (FontWeight.w300) tanpa box/border
    final primaryText = buildPrimaryGlyph(kanji, asKotoba: useKotoba);
    final charLen = primaryText.runes.length;
    final scaleFactor = charLen <= 1
        ? 0.78
        : charLen == 2
            ? 0.56
            : charLen == 3
                ? 0.43
                : 0.34;
    final kanjiFontSize = (zoneHeight * scaleFactor).clamp(44.0, 260.0);
    final kanjiPainter = TextPainter(
      text: TextSpan(
        text: primaryText,
        style: TextStyle(
          color: settings.theme.primaryTextColor,
          fontSize: kanjiFontSize,
          fontWeight: FontWeight.w300,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxBlockWidth * 0.52);

    final availableRight = maxBlockWidth - kanjiPainter.width - gap;
    final maxRightWidth = availableRight > 80.0 ? availableRight : 80.0;

    // 4. Susun 3 baris ringkas di sisi kanan Kanji/Kotoba (floating, tanpa kotak)
    final readingLine =
        buildDisplayReading(kanji, settings, asKotoba: useKotoba);
    final meaningLine = buildDisplayMeaning(kanji, asKotoba: useKotoba);
    final exampleLine = buildDisplaySubLine(kanji, asKotoba: useKotoba);

    final readingPainter = TextPainter(
      text: TextSpan(
        text: readingLine,
        style: TextStyle(
          color: settings.theme.secondaryTextColor,
          fontSize: (zoneHeight * 0.142).clamp(18.0, 48.0),
          fontWeight: FontWeight.w400,
          letterSpacing: 0.4,
          height: 1.25,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxRightWidth);

    final meaningPainter = TextPainter(
      text: TextSpan(
        text: meaningLine,
        style: TextStyle(
          color: settings.theme.primaryTextColor,
          fontSize: (zoneHeight * 0.195).clamp(24.0, 64.0),
          fontWeight: FontWeight.w400,
          letterSpacing: 0.2,
          height: 1.2,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxRightWidth);

    final examplePainter = TextPainter(
      text: TextSpan(
        text: exampleLine,
        style: TextStyle(
          color: settings.theme.tertiaryTextColor,
          fontSize: (zoneHeight * 0.132).clamp(16.0, 44.0),
          fontWeight: FontWeight.w300,
          letterSpacing: 0.3,
          height: 1.25,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxRightWidth);

    // 5. Posisikan blok secara simetris (center-balanced) di dalam safe zone
    final rightActualWidth = [
      readingPainter.width,
      meaningPainter.width,
      examplePainter.width,
    ].reduce((a, b) => a > b ? a : b);

    final totalBlockWidth = kanjiPainter.width + gap + rightActualWidth;
    final maxStartX = w - horizontalMargin - totalBlockWidth;
    final startX = maxStartX <= horizontalMargin
        ? horizontalMargin
        : ((w - totalBlockWidth) / 2).clamp(horizontalMargin, maxStartX);

    final kanjiY = zoneCenterY - (kanjiPainter.height / 2);
    kanjiPainter.paint(canvas, Offset(startX, kanjiY));

    final lineSpacing = zoneHeight * 0.045;
    final rightTotalHeight = readingPainter.height +
        meaningPainter.height +
        examplePainter.height +
        (lineSpacing * 2);

    final rightX = startX + kanjiPainter.width + gap;
    var cursorY = zoneCenterY - (rightTotalHeight / 2);

    readingPainter.paint(canvas, Offset(rightX, cursorY));
    cursorY += readingPainter.height + lineSpacing;

    meaningPainter.paint(canvas, Offset(rightX, cursorY));
    cursorY += meaningPainter.height + lineSpacing;

    examplePainter.paint(canvas, Offset(rightX, cursorY));

    // 6. Encode ke PNG
    final picture = recorder.endRecording();
    final image = await picture.toImage(w.toInt(), h.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    if (byteData == null) {
      throw StateError('Gagal mengonversi Canvas wallpaper ke PNG.');
    }
    return byteData.buffer.asUint8List();
  }

  /// Merender wallpaper Kanji/Kotoba dan menyimpannya ke file PNG lokal di storage aplikasi.
  static Future<File> renderKanjiWallpaperToFile({
    required KanjiModel kanji,
    required WallpaperSettings settings,
    bool asKotoba = false,
    int? widthPx,
    int? heightPx,
  }) async {
    final bytes = await renderKanjiWallpaperBytes(
      kanji: kanji,
      settings: settings,
      asKotoba: asKotoba,
      widthPx: widthPx,
      heightPx: heightPx,
    );

    final dir = await getApplicationSupportDirectory();
    final file = File(p.join(dir.path, _outputFileName));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Memilih Kanji acak dari SQLite sesuai level & mode konten (Kanji / Kotoba).
  static Future<KanjiModel?> pickNextKanji({
    String levelFilter = 'ALL',
    int? excludeKanjiId,
    bool requireKotoba = false,
  }) async {
    final normalizedLevel = levelFilter == 'ALL' ? null : levelFilter;
    KanjiModel? fallback;
    for (int attempt = 0; attempt < 12; attempt++) {
      final candidate =
          await DbHelper.instance.getRandomKanji(level: normalizedLevel);
      if (candidate == null) return null;
      fallback ??= candidate;
      if (requireKotoba && !hasKotobaWithKanji(candidate)) {
        continue;
      }
      if (excludeKanjiId == null || candidate.id != excludeKanjiId) {
        return candidate;
      }
    }
    return fallback;
  }

  /// Mengambil resolusi fisik penuh layar perangkat dari Android WindowMetrics
  /// agar wallpaper tidak ter-zoom / terpotong di Xiaomi MIUI/HyperOS.
  static Future<({int width, int height})?> getRealDisplayMetrics() async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>(
        'getRealDisplayMetrics',
      );
      if (map == null) return null;
      final w = (map['width'] as num?)?.toInt();
      final h = (map['height'] as num?)?.toInt();
      if (w == null || h == null || w < 360 || h < 640) return null;
      return (width: w.clamp(480, 2160), height: h.clamp(800, 4096));
    } catch (_) {
      return null;
    }
  }

  /// Memanggil native Kotlin MethodChannel (`com.nihongopace/wallpaper`) untuk
  /// memasang gambar PNG sebagai wallpaper Lock Screen Android (`FLAG_LOCK`).
  static Future<bool> setLockScreenWallpaper(String imagePath) async {
    final result = await _channel.invokeMethod<bool>(
      'setLockScreenWallpaper',
      {'imagePath': imagePath},
    );
    return result ?? false;
  }

  /// Menyimpan PNG ke Galeri (Pictures/NihongoPace) dan membuka pemilih wallpaper
  /// sistem (sangat direkomendasikan untuk Xiaomi MIUI / HyperOS).
  static Future<WallpaperApplyResult> generateAndOpenSystemWallpaper({
    required KanjiModel kanji,
    required WallpaperSettings settings,
    bool asKotoba = false,
  }) async {
    final effectiveKotoba = asKotoba && hasKotobaWithKanji(kanji);
    final label = buildPrimaryGlyph(kanji, asKotoba: effectiveKotoba);
    try {
      final file = await renderKanjiWallpaperToFile(
        kanji: kanji,
        settings: settings,
        asKotoba: effectiveKotoba,
      );
      final opened = await _channel.invokeMethod<bool>(
            'openSystemWallpaperPicker',
            {'imagePath': file.path},
          ) ??
          false;
      if (!opened) {
        return WallpaperApplyResult(
          success: false,
          kanji: kanji,
          message: 'Gagal membuka pemilih wallpaper sistem.',
        );
      }
      await recordLastApplied(kanji.id, DateTime.now());
      return WallpaperApplyResult(
        success: true,
        kanji: kanji,
        imagePath: file.path,
        message: 'Wallpaper "$label" disimpan ke Galeri & dibuka di pemilih sistem.',
      );
    } catch (e) {
      return WallpaperApplyResult(
        success: false,
        kanji: kanji,
        message: 'Gagal membuka pemilih wallpaper sistem: $e',
      );
    }
  }

  /// Pipeline penuh: pilih Kanji/Kotoba -> render Canvas ke PNG -> set Lock Screen -> simpan riwayat.
  static Future<WallpaperApplyResult> generateAndApplyWallpaper({
    KanjiModel? kanji,
    WallpaperSettings? settings,
    bool? asKotoba,
  }) async {
    final activeSettings = settings ?? await loadSettings();
    final useKotoba = asKotoba ??
        (activeSettings.contentMode == WallpaperContentMode.kotoba ||
            (activeSettings.contentMode == WallpaperContentMode.both &&
                DateTime.now().millisecondsSinceEpoch.isOdd));

    final targetKanji = kanji ??
        await pickNextKanji(
          levelFilter: activeSettings.levelFilter,
          excludeKanjiId: activeSettings.lastKanjiId,
          requireKotoba: useKotoba,
        );

    if (targetKanji == null) {
      return const WallpaperApplyResult(
        success: false,
        message: 'Tidak ada data Kanji tersedia di database lokal.',
      );
    }

    final effectiveKotoba = useKotoba && hasKotobaWithKanji(targetKanji);
    final label = buildPrimaryGlyph(targetKanji, asKotoba: effectiveKotoba);

    try {
      final file = await renderKanjiWallpaperToFile(
        kanji: targetKanji,
        settings: activeSettings,
        asKotoba: effectiveKotoba,
      );
      final applied = await setLockScreenWallpaper(file.path);
      if (!applied) {
        return WallpaperApplyResult(
          success: false,
          kanji: targetKanji,
          imagePath: file.path,
          message: 'Sistem Android menolak pembaruan wallpaper layar kunci.',
        );
      }

      await recordLastApplied(targetKanji.id, DateTime.now());
      return WallpaperApplyResult(
        success: true,
        kanji: targetKanji,
        imagePath: file.path,
        message: 'Wallpaper "$label" berhasil dipasang ke layar kunci.',
      );
    } on MissingPluginException {
      return WallpaperApplyResult(
        success: false,
        kanji: targetKanji,
        message:
            'Channel native Android belum terdaftar. Pastikan MainActivity.kt sudah disalin dari android_templates/.',
      );
    } on PlatformException catch (e) {
      return WallpaperApplyResult(
        success: false,
        kanji: targetKanji,
        message: e.message ?? 'Gagal menerapkan wallpaper layar kunci.',
      );
    } catch (e) {
      return WallpaperApplyResult(
        success: false,
        kanji: targetKanji,
        message: 'Terjadi kesalahan saat merender wallpaper: $e',
      );
    }
  }

  /// Konversi sederhana Hiragana/Katakana ke Romaji untuk baris bacaan wallpaper
  /// (contoh: "やま" -> "yama" sehingga tampil "yama ・ やま").
  static String kanaToRomaji(String input) {
    final normalized = _katakanaToHiragana(input.trim());
    final buffer = StringBuffer();
    int i = 0;
    while (i < normalized.length) {
      final ch = normalized[i];
      if (ch == 'っ' && i + 1 < normalized.length) {
        final next = _matchRomaji(normalized, i + 1);
        if (next != null && next.romaji.isNotEmpty) {
          buffer.write(next.romaji[0]);
          i++;
          continue;
        }
      }
      final match = _matchRomaji(normalized, i);
      if (match != null) {
        buffer.write(match.romaji);
        i += match.length;
      } else {
        buffer.write(ch);
        i++;
      }
    }
    return buffer.toString();
  }

  static String _katakanaToHiragana(String input) {
    final codes = input.runes.map((r) {
      if (r >= 0x30A1 && r <= 0x30F6) return r - 0x60;
      return r;
    });
    return String.fromCharCodes(codes);
  }

  static ({String romaji, int length})? _matchRomaji(String text, int index) {
    if (index + 2 <= text.length) {
      final pair = text.substring(index, index + 2);
      final mapped = _digraphs[pair];
      if (mapped != null) return (romaji: mapped, length: 2);
    }
    final single = text[index];
    final mapped = _monographs[single];
    if (mapped != null) return (romaji: mapped, length: 1);
    return null;
  }

  static const Map<String, String> _digraphs = {
    'きゃ': 'kya', 'きゅ': 'kyu', 'きょ': 'kyo',
    'しゃ': 'sha', 'しゅ': 'shu', 'しょ': 'sho',
    'ちゃ': 'cha', 'ちゅ': 'chu', 'ちょ': 'cho',
    'にゃ': 'nya', 'にゅ': 'nyu', 'にょ': 'nyo',
    'ひゃ': 'hya', 'ひゅ': 'hyu', 'ひょ': 'hyo',
    'みゃ': 'mya', 'みゅ': 'myu', 'みょ': 'myo',
    'りゃ': 'rya', 'りゅ': 'ryu', 'りょ': 'ryo',
    'ぎゃ': 'gya', 'ぎゅ': 'gyu', 'ぎょ': 'gyo',
    'じゃ': 'ja', 'じゅ': 'ju', 'じょ': 'jo',
    'びゃ': 'bya', 'びゅ': 'byu', 'びょ': 'byo',
    'ぴゃ': 'pya', 'ぴゅ': 'pyu', 'ぴょ': 'pyo',
  };

  static const Map<String, String> _monographs = {
    'あ': 'a', 'い': 'i', 'う': 'u', 'え': 'e', 'お': 'o',
    'か': 'ka', 'き': 'ki', 'く': 'ku', 'け': 'ke', 'こ': 'ko',
    'さ': 'sa', 'し': 'shi', 'す': 'su', 'せ': 'se', 'そ': 'so',
    'た': 'ta', 'ち': 'chi', 'つ': 'tsu', 'て': 'te', 'と': 'to',
    'な': 'na', 'に': 'ni', 'ぬ': 'nu', 'ね': 'ne', 'の': 'no',
    'は': 'ha', 'ひ': 'hi', 'ふ': 'fu', 'へ': 'he', 'ほ': 'ho',
    'ま': 'ma', 'み': 'mi', 'む': 'mu', 'め': 'me', 'も': 'mo',
    'や': 'ya', 'ゆ': 'yu', 'よ': 'yo',
    'ら': 'ra', 'り': 'ri', 'る': 'ru', 'れ': 're', 'ろ': 'ro',
    'わ': 'wa', 'を': 'o', 'ん': 'n',
    'が': 'ga', 'ぎ': 'gi', 'ぐ': 'gu', 'げ': 'ge', 'ご': 'go',
    'ざ': 'za', 'じ': 'ji', 'ず': 'zu', 'ぜ': 'ze', 'ぞ': 'zo',
    'だ': 'da', 'ぢ': 'ji', 'づ': 'zu', 'で': 'de', 'ど': 'do',
    'ば': 'ba', 'び': 'bi', 'ぶ': 'bu', 'べ': 'be', 'ぼ': 'bo',
    'ぱ': 'pa', 'ぴ': 'pi', 'ぷ': 'pu', 'ぺ': 'pe', 'ぽ': 'po',
    'ー': '-',
  };
}
