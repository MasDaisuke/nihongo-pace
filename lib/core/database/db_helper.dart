import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../data/models/grammar_model.dart';
import '../../data/models/kanji_model.dart';
import '../../data/models/user_progress_model.dart';
import '../../data/models/user_stats_model.dart';
import '../utils/srs_algorithm.dart';

class LevelSummary {
  final String level;
  final int totalKanji;
  final int totalGrammar;
  final int learnedKanji;
  final int learnedGrammar;
  final int dueCount;

  const LevelSummary({
    required this.level,
    required this.totalKanji,
    required this.totalGrammar,
    required this.learnedKanji,
    required this.learnedGrammar,
    required this.dueCount,
  });

  int get totalItems => totalKanji + totalGrammar;
  int get learnedItems => learnedKanji + learnedGrammar;
  double get masteryRatio => totalItems == 0 ? 0.0 : learnedItems / totalItems;
}

class DbHelper {
  DbHelper._();

  static final DbHelper instance = DbHelper._();

  static const String dbName = 'nihongopace.db';
  static const int dbVersion = 1;

  static const String tableKanji = 'kanji';
  static const String tableGrammar = 'grammar';
  static const String tableUserProgress = 'user_progress';
  static const String tableUserStats = 'user_stats';

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, dbName);

    return openDatabase(
      fullPath,
      version: dbVersion,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableKanji (
        id INTEGER PRIMARY KEY,
        level TEXT NOT NULL,
        character TEXT NOT NULL,
        meaning TEXT NOT NULL,
        kunyomi_hiragana TEXT NOT NULL,
        kunyomi_katakana TEXT NOT NULL,
        onyomi_hiragana TEXT NOT NULL,
        onyomi_katakana TEXT NOT NULL,
        example_word TEXT NOT NULL,
        example_reading TEXT NOT NULL,
        example_meaning TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE $tableGrammar (
        id INTEGER PRIMARY KEY,
        level TEXT NOT NULL,
        pattern TEXT NOT NULL,
        meaning TEXT NOT NULL,
        structure TEXT NOT NULL,
        example_jp TEXT NOT NULL,
        example_reading TEXT NOT NULL,
        example_id TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE $tableUserProgress (
        item_id INTEGER NOT NULL,
        item_type TEXT NOT NULL,
        repetitions INTEGER NOT NULL DEFAULT 0,
        interval_days INTEGER NOT NULL DEFAULT 1,
        ease_factor REAL NOT NULL DEFAULT 2.5,
        next_review_date TEXT NOT NULL,
        PRIMARY KEY (item_id, item_type)
      )
    ''');

    await db.execute('''
      CREATE TABLE $tableUserStats (
        id INTEGER PRIMARY KEY,
        xp INTEGER NOT NULL DEFAULT 0,
        streak_days INTEGER NOT NULL DEFAULT 0,
        last_study_date TEXT
      )
    ''');

    await db.execute('CREATE INDEX idx_kanji_level ON $tableKanji(level)');
    await db.execute('CREATE INDEX idx_grammar_level ON $tableGrammar(level)');
    await db.execute(
      'CREATE INDEX idx_progress_due ON $tableUserProgress(item_type, next_review_date)',
    );

    await db.insert(
      tableUserStats,
      UserStatsModel.initial().toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  // -------------------------
  // KANJI QUERIES
  // -------------------------

  Future<int> getKanjiCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) AS count FROM $tableKanji');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<List<KanjiModel>> getAllKanji() async {
    final db = await database;
    final rows = await db.query(tableKanji, orderBy: 'id ASC');
    return rows.map(KanjiModel.fromMap).toList();
  }

  Future<List<KanjiModel>> getKanjiByLevel(String level) async {
    final db = await database;
    final rows = await db.query(
      tableKanji,
      where: 'level = ?',
      whereArgs: [level],
      orderBy: 'id ASC',
    );
    return rows.map(KanjiModel.fromMap).toList();
  }

  Future<KanjiModel?> getKanjiById(int id) async {
    final db = await database;
    final rows = await db.query(
      tableKanji,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return KanjiModel.fromMap(rows.first);
  }

  Future<KanjiModel?> getRandomKanji({String? level}) async {
    final db = await database;
    final rows = await db.query(
      tableKanji,
      where: level != null ? 'level = ?' : null,
      whereArgs: level != null ? [level] : null,
      orderBy: 'RANDOM()',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return KanjiModel.fromMap(rows.first);
  }

  Future<List<KanjiModel>> getDueKanji({String? level, int limit = 20}) async {
    final db = await database;
    final nowIso = DateTime.now().toIso8601String();
    final levelFilter = level != null ? 'AND k.level = ?' : '';
    final args = <Object>[nowIso, if (level != null) level, limit];

    final rows = await db.rawQuery('''
      SELECT k.*
      FROM $tableKanji k
      LEFT JOIN $tableUserProgress p
        ON p.item_id = k.id AND p.item_type = 'kanji'
      WHERE (p.next_review_date IS NULL OR p.next_review_date <= ?)
        $levelFilter
      ORDER BY
        CASE WHEN p.next_review_date IS NULL THEN 1 ELSE 0 END ASC,
        p.next_review_date ASC,
        k.id ASC
      LIMIT ?
    ''', args);

    return rows.map(KanjiModel.fromMap).toList();
  }

  // -------------------------
  // GRAMMAR QUERIES
  // -------------------------

  Future<int> getGrammarCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) AS count FROM $tableGrammar');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<List<GrammarModel>> getAllGrammar() async {
    final db = await database;
    final rows = await db.query(tableGrammar, orderBy: 'id ASC');
    return rows.map(GrammarModel.fromMap).toList();
  }

  Future<List<GrammarModel>> getGrammarByLevel(String level) async {
    final db = await database;
    final rows = await db.query(
      tableGrammar,
      where: 'level = ?',
      whereArgs: [level],
      orderBy: 'id ASC',
    );
    return rows.map(GrammarModel.fromMap).toList();
  }

  Future<List<GrammarModel>> getDueGrammar({String? level, int limit = 20}) async {
    final db = await database;
    final nowIso = DateTime.now().toIso8601String();
    final levelFilter = level != null ? 'AND g.level = ?' : '';
    final args = <Object>[nowIso, if (level != null) level, limit];

    final rows = await db.rawQuery('''
      SELECT g.*
      FROM $tableGrammar g
      LEFT JOIN $tableUserProgress p
        ON p.item_id = g.id AND p.item_type = 'grammar'
      WHERE (p.next_review_date IS NULL OR p.next_review_date <= ?)
        $levelFilter
      ORDER BY
        CASE WHEN p.next_review_date IS NULL THEN 1 ELSE 0 END ASC,
        p.next_review_date ASC,
        g.id ASC
      LIMIT ?
    ''', args);

    return rows.map(GrammarModel.fromMap).toList();
  }

  // -------------------------
  // SRS & PROGRESS
  // -------------------------

  Future<UserProgressModel?> getProgress(int itemId, String itemType) async {
    final db = await database;
    final rows = await db.query(
      tableUserProgress,
      where: 'item_id = ? AND item_type = ?',
      whereArgs: [itemId, itemType],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return UserProgressModel.fromMap(rows.first);
  }

  Future<void> upsertProgress(UserProgressModel progress) async {
    final db = await database;
    await db.insert(
      tableUserProgress,
      progress.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Menghitung jadwal SRS baru (SM-2), menyimpan progress, serta menambah XP & streak harian.
  Future<UserProgressModel> recordReview({
    required int itemId,
    required String itemType,
    required int quality,
    int xpReward = 15,
  }) async {
    final existing = await getProgress(itemId, itemType);
    final srs = SrsAlgorithm.calculate(
      quality: quality,
      previousRepetitions: existing?.repetitions ?? 0,
      previousIntervalDays: existing?.intervalDays ?? 1,
      previousEaseFactor: existing?.easeFactor ?? 2.5,
    );

    final updated = UserProgressModel(
      itemId: itemId,
      itemType: itemType,
      repetitions: srs.repetitions,
      intervalDays: srs.intervalDays,
      easeFactor: srs.easeFactor,
      nextReviewDate: srs.nextReviewDate,
    );

    await upsertProgress(updated);
    await addXpAndUpdateStreak(quality >= 3 ? xpReward : 5);
    return updated;
  }

  // -------------------------
  // USER STATS & LEVEL SUMMARY
  // -------------------------

  Future<UserStatsModel> getUserStats() async {
    final db = await database;
    final rows = await db.query(tableUserStats, where: 'id = 1', limit: 1);
    if (rows.isEmpty) {
      final initial = UserStatsModel.initial();
      await db.insert(
        tableUserStats,
        initial.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return initial;
    }
    return UserStatsModel.fromMap(rows.first);
  }

  Future<UserStatsModel> addXpAndUpdateStreak(int deltaXp) async {
    final db = await database;
    final current = await getUserStats();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    int nextStreak = current.streakDays;
    if (current.lastStudyDate == null) {
      nextStreak = 1;
    } else {
      final last = DateTime(
        current.lastStudyDate!.year,
        current.lastStudyDate!.month,
        current.lastStudyDate!.day,
      );
      final dayDiff = today.difference(last).inDays;
      if (dayDiff == 1) {
        nextStreak = current.streakDays + 1;
      } else if (dayDiff > 1) {
        nextStreak = 1;
      }
    }

    final updated = current.copyWith(
      xp: current.xp + deltaXp,
      streakDays: nextStreak,
      lastStudyDate: now,
    );

    await db.update(
      tableUserStats,
      updated.toMap(),
      where: 'id = 1',
    );
    return updated;
  }

  Future<LevelSummary> getLevelSummary(String level) async {
    final db = await database;
    final nowIso = DateTime.now().toIso8601String();

    final totalKanji = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM $tableKanji WHERE level = ?',
            [level],
          ),
        ) ??
        0;

    final totalGrammar = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM $tableGrammar WHERE level = ?',
            [level],
          ),
        ) ??
        0;

    final learnedKanji = Sqflite.firstIntValue(
          await db.rawQuery('''
            SELECT COUNT(*) FROM $tableKanji k
            INNER JOIN $tableUserProgress p
              ON p.item_id = k.id AND p.item_type = 'kanji'
            WHERE k.level = ? AND p.repetitions > 0
          ''', [level]),
        ) ??
        0;

    final learnedGrammar = Sqflite.firstIntValue(
          await db.rawQuery('''
            SELECT COUNT(*) FROM $tableGrammar g
            INNER JOIN $tableUserProgress p
              ON p.item_id = g.id AND p.item_type = 'grammar'
            WHERE g.level = ? AND p.repetitions > 0
          ''', [level]),
        ) ??
        0;

    final dueKanji = Sqflite.firstIntValue(
          await db.rawQuery('''
            SELECT COUNT(*) FROM $tableKanji k
            LEFT JOIN $tableUserProgress p
              ON p.item_id = k.id AND p.item_type = 'kanji'
            WHERE k.level = ? AND (p.next_review_date IS NULL OR p.next_review_date <= ?)
          ''', [level, nowIso]),
        ) ??
        0;

    final dueGrammar = Sqflite.firstIntValue(
          await db.rawQuery('''
            SELECT COUNT(*) FROM $tableGrammar g
            LEFT JOIN $tableUserProgress p
              ON p.item_id = g.id AND p.item_type = 'grammar'
            WHERE g.level = ? AND (p.next_review_date IS NULL OR p.next_review_date <= ?)
          ''', [level, nowIso]),
        ) ??
        0;

    return LevelSummary(
      level: level,
      totalKanji: totalKanji,
      totalGrammar: totalGrammar,
      learnedKanji: learnedKanji,
      learnedGrammar: learnedGrammar,
      dueCount: dueKanji + dueGrammar,
    );
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
