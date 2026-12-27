import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/grammar_model.dart';
import '../../data/models/kanji_model.dart';
import '../../data/models/user_stats_model.dart';
import '../database/db_helper.dart';

const List<String> jlptLevels = ['N5', 'N4', 'N3', 'N2', 'N1'];

final dbHelperProvider = Provider<DbHelper>((ref) => DbHelper.instance);

/// Mode tema aplikasi: Dark atau Light (ikon navigasi monokrom hitam/putih).
final appThemeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);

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
