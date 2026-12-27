import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/db_helper.dart';
import '../../core/services/background_worker.dart';
import '../../core/services/wallpaper_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/kanji_model.dart';

class _WallpaperEntry {
  final KanjiModel kanji;
  final bool isKotoba;

  const _WallpaperEntry({required this.kanji, required this.isKotoba});

  String get key => '${isKotoba ? 'k' : 'c'}_${kanji.id}';
  String get displayHead =>
      WallpaperService.buildPrimaryGlyph(kanji, asKotoba: isKotoba);
  String get displayMeaning =>
      WallpaperService.buildDisplayMeaning(kanji, asKotoba: isKotoba);
}

class WallpaperConfigScreen extends ConsumerStatefulWidget {
  final bool embedded;

  const WallpaperConfigScreen({super.key, this.embedded = false});

  @override
  ConsumerState<WallpaperConfigScreen> createState() =>
      _WallpaperConfigScreenState();
}

class _WallpaperConfigScreenState extends ConsumerState<WallpaperConfigScreen> {
  bool _loading = true;
  bool _saving = false;
  bool _applying = false;
  bool _showSafeZoneGuide = false;
  bool _metricsCaptured = false;

  WallpaperSettings _settings = const WallpaperSettings();
  _WallpaperEntry? _selectedEntry;
  List<KanjiModel> _allLevelKanji = const [];
  String _searchQuery = '';
  int _visibleLimit = 20;

  static const KanjiModel _fallbackKanji = KanjiModel(
    id: 0,
    level: 'N5',
    character: '山',
    meaning: 'gunung',
    kunyomiHiragana: 'やま',
    kunyomiKatakana: 'ヤマ',
    onyomiHiragana: 'さん',
    onyomiKatakana: 'サン',
    exampleWord: '富士山',
    exampleReading: 'ふじさん',
    exampleMeaning: 'Gunung Fuji',
  );

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_metricsCaptured) {
      _metricsCaptured = true;
      _captureScreenMetrics();
    }
  }

  Future<void> _captureScreenMetrics() async {
    final nativeMetrics = await WallpaperService.getRealDisplayMetrics();
    int widthPx;
    int heightPx;
    if (nativeMetrics != null) {
      widthPx = nativeMetrics.width;
      heightPx = nativeMetrics.height;
    } else {
      if (!mounted) return;
      final size = MediaQuery.sizeOf(context);
      final dpr = MediaQuery.devicePixelRatioOf(context);
      widthPx = (size.width * dpr).round().clamp(480, 2160);
      heightPx = (size.height * dpr).round().clamp(800, 4096);
    }
    await WallpaperService.saveScreenMetrics(widthPx, heightPx);
    if (!mounted) return;
    setState(() {
      _settings = _settings.copyWith(
        screenWidthPx: widthPx,
        screenHeightPx: heightPx,
      );
    });
  }

  Future<List<KanjiModel>> _loadKanjiForFilter(String levelFilter) async {
    if (levelFilter == 'ALL') {
      return DbHelper.instance.getAllKanji();
    }
    return DbHelper.instance.getKanjiByLevel(levelFilter);
  }

  List<_WallpaperEntry> _buildEntries(
    List<KanjiModel> source,
    WallpaperContentMode mode,
    String query,
  ) {
    final entries = <_WallpaperEntry>[];
    final q = query.trim().toLowerCase();

    bool matches(KanjiModel k, bool asKotoba) {
      if (q.isEmpty) return true;
      if (asKotoba) {
        return k.exampleWord.toLowerCase().contains(q) ||
            k.exampleReading.toLowerCase().contains(q) ||
            k.exampleMeaning.toLowerCase().contains(q) ||
            k.character.contains(q) ||
            k.level.toLowerCase() == q;
      }
      return k.character.contains(q) ||
          k.meaning.toLowerCase().contains(q) ||
          k.kunyomiHiragana.contains(q) ||
          k.onyomiHiragana.contains(q) ||
          k.exampleWord.contains(q) ||
          k.level.toLowerCase() == q;
    }

    if (mode == WallpaperContentMode.kanji || mode == WallpaperContentMode.both) {
      for (final k in source) {
        if (matches(k, false)) {
          entries.add(_WallpaperEntry(kanji: k, isKotoba: false));
        }
      }
    }

    if (mode == WallpaperContentMode.kotoba || mode == WallpaperContentMode.both) {
      for (final k in source) {
        if (WallpaperService.hasKotobaWithKanji(k) && matches(k, true)) {
          entries.add(_WallpaperEntry(kanji: k, isKotoba: true));
        }
      }
    }

    return entries;
  }

  Future<void> _loadInitialData() async {
    final settings = await WallpaperService.loadSettings();
    final all = await _loadKanjiForFilter(settings.levelFilter);
    final entries = _buildEntries(all, settings.contentMode, '');

    _WallpaperEntry? initial;
    if (settings.lastKanjiId != null) {
      for (final e in entries) {
        if (e.kanji.id == settings.lastKanjiId) {
          initial = e;
          break;
        }
      }
    }
    initial ??= entries.isNotEmpty
        ? entries.first
        : const _WallpaperEntry(kanji: _fallbackKanji, isKotoba: false);

    if (!mounted) return;
    setState(() {
      _settings = settings;
      _allLevelKanji = all;
      _selectedEntry = initial;
      _loading = false;
    });
  }

  Future<void> _updateSettings(
    WallpaperSettings next, {
    bool reloadDataset = false,
    bool syncWorker = false,
    String? feedback,
  }) async {
    setState(() {
      _settings = next;
      _saving = true;
      if (reloadDataset) _visibleLimit = 20;
    });

    await WallpaperService.saveSettings(next);
    if (syncWorker) {
      await BackgroundWorker.syncSchedule(next);
    }

    var nextDataset = _allLevelKanji;
    if (reloadDataset) {
      nextDataset = await _loadKanjiForFilter(next.levelFilter);
    }

    final entries = _buildEntries(nextDataset, next.contentMode, _searchQuery);
    var nextSelected = _selectedEntry;
    if (entries.isNotEmpty &&
        (nextSelected == null ||
            !entries.any((e) => e.key == nextSelected!.key))) {
      nextSelected = entries.first;
    }

    if (!mounted) return;
    setState(() {
      _allLevelKanji = nextDataset;
      _selectedEntry = nextSelected;
      _saving = false;
    });

    if (feedback != null) {
      _showSnack(feedback);
    }
  }

  Future<void> _shuffleEntry() async {
    final entries =
        _buildEntries(_allLevelKanji, _settings.contentMode, _searchQuery);
    if (entries.isEmpty) return;
    final currentIdx = _selectedEntry == null
        ? -1
        : entries.indexWhere((e) => e.key == _selectedEntry!.key);
    final nextIdx =
        (DateTime.now().microsecondsSinceEpoch + currentIdx + 1) % entries.length;
    setState(() => _selectedEntry = entries[nextIdx]);
  }

  Future<void> _applyWallpaperNow() async {
    if (_applying) return;
    setState(() => _applying = true);

    final entry = _selectedEntry ??
        const _WallpaperEntry(kanji: _fallbackKanji, isKotoba: false);

    final result = await WallpaperService.generateAndApplyWallpaper(
      kanji: entry.kanji,
      settings: _settings,
      asKotoba: entry.isKotoba,
    );

    if (!mounted) return;
    final refreshed = await WallpaperService.loadSettings();
    if (!mounted) return;

    setState(() {
      _applying = false;
      _settings = refreshed;
    });

    _showSnack(result.message, isError: !result.success);
  }

  Future<void> _applyViaSystemPicker() async {
    if (_applying) return;
    setState(() => _applying = true);

    final entry = _selectedEntry ??
        const _WallpaperEntry(kanji: _fallbackKanji, isKotoba: false);

    final result = await WallpaperService.generateAndOpenSystemWallpaper(
      kanji: entry.kanji,
      settings: _settings,
      asKotoba: entry.isKotoba,
    );

    if (!mounted) return;
    final refreshed = await WallpaperService.loadSettings();
    if (!mounted) return;

    setState(() {
      _applying = false;
      _settings = refreshed;
    });

    _showSnack(result.message, isError: !result.success);
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? const Color(0xFF9E3229) : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return 'Belum pernah diterapkan';
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$dd/$mm/${dt.year} • $hh:$min';
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final activeEntry = _selectedEntry ??
        const _WallpaperEntry(kanji: _fallbackKanji, isKotoba: false);
    final filteredEntries =
        _buildEntries(_allLevelKanji, _settings.contentMode, _searchQuery);

    final content = _loading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, widget.embedded ? 96 : 32),
            children: [
              _buildPreviewCard(c, activeEntry),
              const SizedBox(height: 14),
              _buildAutoUpdateCard(c),
              const SizedBox(height: 14),
              _buildThemeCard(c),
              const SizedBox(height: 14),
              _buildContentSettingsCard(c, activeEntry, filteredEntries),
            ],
          );

    if (widget.embedded) return content;

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Text(
          'Layar Kunci Kanji',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: c.text,
          ),
        ),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildPreviewCard(AppColors c, _WallpaperEntry entry) {
    final yPct = (_settings.safeZoneTopRatio * 100).round();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Preview Layar Kunci',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Borderless • Monokrom • Posisi Y $yPct%–${yPct + 11}%',
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                  ],
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () =>
                    setState(() => _showSafeZoneGuide = !_showSafeZoneGuide),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _showSafeZoneGuide ? c.accentSoft : c.surface2,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _showSafeZoneGuide ? c.accent : c.border,
                    ),
                  ),
                  child: Text(
                    'Safe Zone',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _showSafeZoneGuide ? c.accentText : c.text,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: _LockScreenMockup(
              kanji: entry.kanji,
              asKotoba: entry.isKotoba,
              settings: _settings,
              showSafeZoneGuide: _showSafeZoneGuide,
            ),
          ),
          const SizedBox(height: 14),

          // Posisi Vertikal Lock Screen (Khusus Xiaomi / HyperOS & berbagai style jam)
          Text(
            'Posisi Vertikal di Layar Kunci ($yPct%) — sesuaikan dengan jam HP',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ('Android (28%)', 0.28),
              ('Xiaomi / HyperOS (40%)', 0.40),
              ('Tengah (50%)', 0.50),
            ].map((preset) {
              final (label, ratio) = preset;
              final active = (_settings.safeZoneTopRatio - ratio).abs() < 0.015;
              return ChoiceChip(
                label: Text(label),
                selected: active,
                selectedColor: c.accent,
                backgroundColor: c.surface2,
                side: BorderSide(color: active ? c.accent : c.border),
                labelStyle: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: active ? Colors.white : c.text,
                ),
                onSelected: (_) {
                  _updateSettings(_settings.copyWith(safeZoneTopRatio: ratio));
                },
              );
            }).toList(),
          ),
          Slider(
            value: _settings.safeZoneTopRatio.clamp(0.24, 0.60),
            min: 0.24,
            max: 0.60,
            divisions: 36,
            activeColor: c.accent,
            label: '$yPct%',
            onChanged: (v) {
              setState(() {
                _settings = _settings.copyWith(safeZoneTopRatio: v);
              });
            },
            onChangeEnd: (v) {
              _updateSettings(_settings.copyWith(safeZoneTopRatio: v));
            },
          ),
          const SizedBox(height: 6),

          Row(
            children: [
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: _shuffleEntry,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.text,
                    side: BorderSide(color: c.borderStrong),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  icon: const Icon(Icons.shuffle_rounded, size: 17),
                  label: const Text('Acak'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  onPressed: _applying ? null : _applyWallpaperNow,
                  style: FilledButton.styleFrom(
                    backgroundColor: c.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  icon: _applying
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.wallpaper_rounded, size: 17),
                  label: Text(
                    _applying ? 'Menerapkan...' : 'Terapkan Langsung',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _applying ? null : _applyViaSystemPicker,
              style: OutlinedButton.styleFrom(
                foregroundColor: c.text,
                side: BorderSide(color: c.borderStrong),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              icon: const Icon(Icons.smartphone_rounded, size: 17),
              label: const Text(
                'Pasang via Sistem (Rekomendasi Xiaomi / HyperOS)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: c.surfaceInset,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Resolusi: ${_settings.screenWidthPx} × ${_settings.screenHeightPx} px',
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
                Text(
                  _formatDateTime(_settings.lastUpdatedAt),
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAutoUpdateCard(AppColors c) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.autorenew_rounded, color: c.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pembaruan Otomatis',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Ganti Kanji & Kotoba layar kunci berkala (WorkManager)',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _settings.autoUpdateEnabled,
                activeThumbColor: c.accent,
                onChanged: (enabled) {
                  _updateSettings(
                    _settings.copyWith(autoUpdateEnabled: enabled),
                    syncWorker: true,
                    feedback: enabled
                        ? 'Auto-update layar kunci aktif (tiap ${_settings.intervalHours} jam)'
                        : 'Auto-update layar kunci dinonaktifkan',
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Interval Pembaruan',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: WallpaperSettings.intervalOptions.map((hours) {
              final selected = _settings.intervalHours == hours;
              return ChoiceChip(
                label: Text('$hours Jam'),
                selected: selected,
                selectedColor: c.accent,
                backgroundColor: c.surface2,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : c.text,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 12,
                ),
                side: BorderSide(color: selected ? c.accent : c.border),
                onSelected: _settings.autoUpdateEnabled
                    ? (_) {
                        _updateSettings(
                          _settings.copyWith(intervalHours: hours),
                          syncWorker: true,
                          feedback:
                              'Interval wallpaper diatur ke setiap $hours jam',
                        );
                      }
                    : null,
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildThemeCard(AppColors c) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tema Monokrom Wallpaper',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: c.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tipografi Kanji & Kotoba Light (w300) tanpa kotak kartu',
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: WallpaperTheme.values.map((theme) {
              final selected = _settings.theme == theme;
              final isDark = theme == WallpaperTheme.dark;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: isDark ? 6 : 0,
                    left: isDark ? 0 : 6,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      _updateSettings(_settings.copyWith(theme: theme));
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.surface2,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? c.accent : c.border,
                          width: selected ? 1.6 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: theme.backgroundColor,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.borderStrong),
                            ),
                            child: Text(
                              '山',
                              style: TextStyle(
                                color: theme.primaryTextColor,
                                fontSize: 18,
                                fontWeight: FontWeight.w300,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  theme.label,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: c.text,
                                  ),
                                ),
                                Text(
                                  isDark ? 'Teks putih' : 'Teks hitam',
                                  style: TextStyle(fontSize: 11, color: c.muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildContentSettingsCard(
    AppColors c,
    _WallpaperEntry activeEntry,
    List<_WallpaperEntry> filteredEntries,
  ) {
    final visibleEntries = filteredEntries.take(_visibleLimit).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Konten & Format Bacaan',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: c.text,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Jenis Konten Layar Kunci',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: WallpaperContentMode.values.map((mode) {
              final selected = _settings.contentMode == mode;
              return ChoiceChip(
                label: Text(mode.label),
                selected: selected,
                selectedColor: c.accent,
                backgroundColor: c.surface2,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : c.text,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 12,
                ),
                side: BorderSide(color: selected ? c.accent : c.border),
                onSelected: (_) {
                  setState(() => _visibleLimit = 20);
                  _updateSettings(_settings.copyWith(contentMode: mode));
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Text(
            'Sumber Level JLPT',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: WallpaperSettings.levelOptions.map((level) {
              final selected = _settings.levelFilter == level;
              return ChoiceChip(
                label: Text(level == 'ALL' ? 'Semua' : level),
                selected: selected,
                selectedColor: c.accent,
                backgroundColor: c.surface2,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : c.text,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 12,
                ),
                side: BorderSide(color: selected ? c.accent : c.border),
                onSelected: (_) {
                  _updateSettings(
                    _settings.copyWith(levelFilter: level),
                    reloadDataset: true,
                  );
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Katalog Dataset (${filteredEntries.length} item)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.muted,
                ),
              ),
              Text(
                'Tampil ${visibleEntries.length}',
                style: TextStyle(fontSize: 11, color: c.muted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            style: TextStyle(color: c.text, fontSize: 13),
            onChanged: (v) => setState(() {
              _searchQuery = v;
              _visibleLimit = 20;
            }),
            decoration: InputDecoration(
              hintText: 'Cari Kanji, Kotoba, arti, atau bacaan...',
              hintStyle: TextStyle(fontSize: 12, color: c.muted),
              prefixIcon: Icon(Icons.search, size: 18, color: c.muted),
              filled: true,
              fillColor: c.surface2,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
            ),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: visibleEntries.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 2.25,
            ),
            itemBuilder: (_, index) {
              final item = visibleEntries[index];
              final isSelected = activeEntry.key == item.key;
              return InkWell(
                borderRadius: BorderRadius.circular(13),
                onTap: () => setState(() => _selectedEntry = item),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: isSelected ? c.accent : c.border,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Flexible(
                        flex: 0,
                        child: Text(
                          item.displayHead,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: item.isKotoba ? 15 : 23,
                            fontWeight: FontWeight.w300,
                            color: c.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.displayMeaning,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: c.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item.isKotoba ? 'Kotoba' : 'Kanji'} • ${item.kanji.level}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                color: c.accentText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          if (visibleEntries.length < filteredEntries.length) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => setState(() => _visibleLimit += 36),
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.text,
                  side: BorderSide(color: c.borderStrong),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Muat Lebih Banyak (${visibleEntries.length}/${filteredEntries.length})',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Jenis Bacaan',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: WallpaperReadingType.values.map((type) {
              final selected = _settings.readingType == type;
              return ChoiceChip(
                label: Text(type.label),
                selected: selected,
                selectedColor: c.accent,
                backgroundColor: c.surface2,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : c.text,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 12,
                ),
                side: BorderSide(color: selected ? c.accent : c.border),
                onSelected: (_) {
                  _updateSettings(_settings.copyWith(readingType: type));
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Text(
            'Aksara Kana (disertai Romaji)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: WallpaperKanaScript.values.map((script) {
              final selected = _settings.kanaScript == script;
              final sample = script == WallpaperKanaScript.hiragana
                  ? 'Hiragana (yama ・ やま)'
                  : 'Katakana (yama ・ ヤマ)';
              return ChoiceChip(
                label: Text(sample),
                selected: selected,
                selectedColor: c.accent,
                backgroundColor: c.surface2,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : c.text,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 12,
                ),
                side: BorderSide(color: selected ? c.accent : c.border),
                onSelected: (_) {
                  _updateSettings(_settings.copyWith(kanaScript: script));
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// Mockup visual layar kunci Android proporsional yang mencerminkan hasil
/// render Canvas WallpaperService (monokrom, borderless, w300, posisi Y dinamis).
class _LockScreenMockup extends StatelessWidget {
  final KanjiModel kanji;
  final bool asKotoba;
  final WallpaperSettings settings;
  final bool showSafeZoneGuide;

  const _LockScreenMockup({
    required this.kanji,
    required this.asKotoba,
    required this.settings,
    required this.showSafeZoneGuide,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final timeLabel =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final primaryGlyph =
        WallpaperService.buildPrimaryGlyph(kanji, asKotoba: asKotoba);
    final readingLine = WallpaperService.buildDisplayReading(
      kanji,
      settings,
      asKotoba: asKotoba,
    );
    final meaningLine =
        WallpaperService.buildDisplayMeaning(kanji, asKotoba: asKotoba);
    final subLine =
        WallpaperService.buildDisplaySubLine(kanji, asKotoba: asKotoba);

    final charLen = primaryGlyph.runes.length;
    final glyphScale = charLen <= 1
        ? 0.76
        : charLen == 2
            ? 0.54
            : charLen == 3
                ? 0.42
                : 0.34;

    return Container(
      width: 224,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.of(context).borderStrong, width: 3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x52000000),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: AspectRatio(
          aspectRatio: 9 / 19.5,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final h = constraints.maxHeight;
              final w = constraints.maxWidth;
              final safeTop = h * settings.safeZoneTopRatio;
              final safeHeight = h *
                  (settings.safeZoneBottomRatio - settings.safeZoneTopRatio);

              return Container(
                color: settings.theme.backgroundColor,
                child: Stack(
                  children: [
                    Positioned(
                      top: 10,
                      left: 16,
                      right: 16,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '5G',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w500,
                              color: settings.theme.tertiaryTextColor,
                            ),
                          ),
                          Icon(
                            Icons.battery_full_rounded,
                            size: 12,
                            color: settings.theme.tertiaryTextColor,
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: h * 0.10,
                      left: 0,
                      right: 0,
                      child: Column(
                        children: [
                          Text(
                            timeLabel,
                            style: TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.w200,
                              letterSpacing: 1.5,
                              height: 1.0,
                              color: settings.theme.primaryTextColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Minggu, 27 Des',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w400,
                              color: settings.theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (showSafeZoneGuide)
                      Positioned(
                        top: safeTop,
                        left: 0,
                        right: 0,
                        height: safeHeight,
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Color(0x1EE06351),
                            border: Border.symmetric(
                              horizontal: BorderSide(
                                color: Color(0xAAE06351),
                                width: 1,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: safeTop,
                      left: w * 0.08,
                      right: w * 0.08,
                      height: safeHeight,
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: w * 0.44),
                              child: Text(
                                primaryGlyph,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: safeHeight * glyphScale,
                                  fontWeight: FontWeight.w300,
                                  height: 1.0,
                                  color: settings.theme.primaryTextColor,
                                ),
                              ),
                            ),
                            SizedBox(width: w * 0.04),
                            Flexible(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    readingLine,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: safeHeight * 0.142,
                                      fontWeight: FontWeight.w400,
                                      color: settings.theme.secondaryTextColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    meaningLine,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: safeHeight * 0.19,
                                      fontWeight: FontWeight.w400,
                                      color: settings.theme.primaryTextColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    subLine,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: safeHeight * 0.132,
                                      fontWeight: FontWeight.w300,
                                      color: settings.theme.tertiaryTextColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 16,
                      left: 0,
                      right: 0,
                      child: Column(
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            size: 15,
                            color: settings.theme.tertiaryTextColor,
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: 64,
                            height: 3,
                            decoration: BoxDecoration(
                              color: settings.theme.tertiaryTextColor,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
