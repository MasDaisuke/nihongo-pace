// TODO (Fase 1): Implementasikan DatabaseHelper dengan sqflite
// Tabel yang dibutuhkan:
// 1. kanji (id, level, character, meaning, kunyomi_hiragana, kunyomi_katakana, onyomi_hiragana, onyomi_katakana, example_word, example_reading, example_meaning)
// 2. grammar (id, level, pattern, meaning, structure, example_jp, example_reading, example_id)
// 3. user_progress (item_id, item_type, repetitions, interval_days, ease_factor, next_review_date)
// 4. user_stats (id, xp, streak_days, last_study_date)

class DbHelper {
  static const String dbName = 'nihongopace.db';
  static const int dbVersion = 1;
}
