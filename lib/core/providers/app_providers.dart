import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/grammar_model.dart';
import '../../data/models/kanji_model.dart';
import '../../data/models/user_stats_model.dart';
import '../database/db_helper.dart';

const List<String> jlptLevels = ['N5', 'N4', 'N3', 'N2', 'N1'];

final dbHelperProvider = Provider<DbHelper>((ref) => DbHelper.instance);

final selectedLevelProvider = StateProvider<String>((ref) => 'N5');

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
