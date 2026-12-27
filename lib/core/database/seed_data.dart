import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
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

List<Map<String, dynamic>> _parseKanjiJsonInIsolate(String rawJson) {
  final List<dynamic> decoded = jsonDecode(rawJson) as List<dynamic>;
  return decoded
      .map((item) => KanjiModel.fromMap(Map<String, dynamic>.from(item as Map)).toMap())
      .toList(growable: false);
}

List<Map<String, dynamic>> _parseGrammarJsonInIsolate(String rawJson) {
  final List<dynamic> decoded = jsonDecode(rawJson) as List<dynamic>;
  return decoded
      .map((item) => GrammarModel.fromMap(Map<String, dynamic>.from(item as Map)).toMap())
      .toList(growable: false);
}

class SeedDataLoader {
  static const String kanjiAssetPath = 'assets/data/kanji_n5_n1.json';
  static const String grammarAssetPath = 'assets/data/grammar_n5_n1.json';

  /// Memuat data Kanji dan Grammar dari assets JSON ke SQLite jika tabel masih kosong.
  /// Parsing JSON dijalankan di background isolate (compute) agar UI tetap 60fps & responsif.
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
      final kanjiMaps = await compute(_parseKanjiJsonInIsolate, rawJson);

      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final map in kanjiMaps) {
          batch.insert(
            DbHelper.tableKanji,
            map,
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        await batch.commit(noResult: true);
      });
      kanjiInserted = kanjiMaps.length;
    }

    if (existingGrammar == 0) {
      final rawJson = await rootBundle.loadString(grammarAssetPath);
      final grammarMaps = await compute(_parseGrammarJsonInIsolate, rawJson);

      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final map in grammarMaps) {
          batch.insert(
            DbHelper.tableGrammar,
            map,
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        await batch.commit(noResult: true);
      });
      grammarInserted = grammarMaps.length;
    }

    return SeedResult(
      kanjiInserted: kanjiInserted,
      grammarInserted: grammarInserted,
      alreadySeeded: false,
    );
  }
}
