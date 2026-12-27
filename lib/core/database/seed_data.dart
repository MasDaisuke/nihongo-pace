import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:sqflite/sqflite.dart';

import '../../data/models/grammar_model.dart';
import '../../data/models/kanji_model.dart';
import 'db_helper.dart';

class SeedResult {
  final int kanjiInserted;
  final int grammarInserted;
  final bool alreadySeeded;

  const SeedResult({
    required this.kanjiInserted,
    required this.grammarInserted,
    required this.alreadySeeded,
  });
}

class SeedDataLoader {
  static const String kanjiAssetPath = 'assets/data/kanji_sample.json';
  static const String grammarAssetPath = 'assets/data/grammar_sample.json';

  /// Memuat data Kanji dan Grammar dari assets JSON ke SQLite jika tabel masih kosong.
  static Future<SeedResult> seedIfEmpty({DbHelper? dbHelper}) async {
    final helper = dbHelper ?? DbHelper.instance;
    final db = await helper.database;

    final existingKanji = await helper.getKanjiCount();
    final existingGrammar = await helper.getGrammarCount();

    if (existingKanji > 0 && existingGrammar > 0) {
      return const SeedResult(
        kanjiInserted: 0,
        grammarInserted: 0,
        alreadySeeded: true,
      );
    }

    int kanjiInserted = 0;
    int grammarInserted = 0;

    if (existingKanji == 0) {
      final rawJson = await rootBundle.loadString(kanjiAssetPath);
      final List<dynamic> decoded = jsonDecode(rawJson) as List<dynamic>;
      final kanjiList = decoded
          .map((item) => KanjiModel.fromMap(Map<String, dynamic>.from(item as Map)))
          .toList();

      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final kanji in kanjiList) {
          batch.insert(
            DbHelper.tableKanji,
            kanji.toMap(),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        await batch.commit(noResult: true);
      });
      kanjiInserted = kanjiList.length;
    }

    if (existingGrammar == 0) {
      final rawJson = await rootBundle.loadString(grammarAssetPath);
      final List<dynamic> decoded = jsonDecode(rawJson) as List<dynamic>;
      final grammarList = decoded
          .map((item) => GrammarModel.fromMap(Map<String, dynamic>.from(item as Map)))
          .toList();

      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final grammar in grammarList) {
          batch.insert(
            DbHelper.tableGrammar,
            grammar.toMap(),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        await batch.commit(noResult: true);
      });
      grammarInserted = grammarList.length;
    }

    return SeedResult(
      kanjiInserted: kanjiInserted,
      grammarInserted: grammarInserted,
      alreadySeeded: false,
    );
  }
}
