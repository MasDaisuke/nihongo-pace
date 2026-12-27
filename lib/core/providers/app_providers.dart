import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/grammar_model.dart';
import '../../data/models/kanji_model.dart';
import '../../data/models/user_stats_model.dart';
import '../database/db_helper.dart';

const List<String> jlptLevels = ['N5', 'N4', 'N3', 'N2', 'N1'];

final dbHelperProvider = Provider<DbHelper>((ref) => DbHelper.instance);

/// Tab aktif pada MainShell (0 = Beranda, 1 = Belajar, 2 = Pengingat, 3 = Wallpaper).
final activeTabProvider = StateProvider<int>((ref) => 0);

/// Mode tema aplikasi tersimpan di SharedPreferences (Dark / Light).
class AppThemeModeNotifier extends StateNotifier<ThemeMode> {
  static const String _prefKey = 'app_theme_mode';

  AppThemeModeNotifier() : super(ThemeMode.dark) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefKey);
    if (saved == 'light') {
      state = ThemeMode.light;
    } else if (saved == 'dark') {
      state = ThemeMode.dark;
    }
  }

  Future<void> toggle() async {
    final next = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, next == ThemeMode.light ? 'light' : 'dark');
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, mode == ThemeMode.light ? 'light' : 'dark');
  }
}

final appThemeModeProvider =
    StateNotifierProvider<AppThemeModeNotifier, ThemeMode>(
  (ref) => AppThemeModeNotifier(),
);

final selectedLevelProvider = StateProvider<String>((ref) => 'N5');

/// Preferensi aksara bacaan untuk kuis & flashcard (false = Hiragana, true = Katakana).
final useKatakanaReadingProvider = StateProvider<bool>((ref) => false);

final userStatsProvider = FutureProvider<UserStatsModel>((ref) async {
  return ref.read(dbHelperProvider).getUserStats();
});

final levelSummaryProvider =
    FutureProvider.family<LevelSummary, String>((ref, level) async {
  return ref.read(dbHelperProvider).getLevelSummary(level);
});

final kanjiByLevelProvider =
    FutureProvider.family<List<KanjiModel>, String>((ref, level) async {
  return ref.read(dbHelperProvider).getKanjiByLevel(level);
});

final grammarByLevelProvider =
    FutureProvider.family<List<GrammarModel>, String>((ref, level) async {
  return ref.read(dbHelperProvider).getGrammarByLevel(level);
});

final dueKanjiProvider =
    FutureProvider.family<List<KanjiModel>, String>((ref, level) async {
  return ref.read(dbHelperProvider).getDueKanji(level: level, limit: 15);
});

final dueGrammarProvider =
    FutureProvider.family<List<GrammarModel>, String>((ref, level) async {
  return ref.read(dbHelperProvider).getDueGrammar(level: level, limit: 15);
});

void refreshLearningProviders(WidgetRef ref, String level) {
  ref.invalidate(userStatsProvider);
  ref.invalidate(levelSummaryProvider(level));
  ref.invalidate(dueKanjiProvider(level));
  ref.invalidate(dueGrammarProvider(level));
}
