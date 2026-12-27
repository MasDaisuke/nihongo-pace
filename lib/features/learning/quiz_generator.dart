import 'dart:math';

import '../../data/models/grammar_model.dart';
import '../../data/models/kanji_model.dart';

enum LearningTrack { kanji, grammar }

enum LearningMode { flashcard, quiz }

enum QuizType { kanjiMeaning, kanjiReading, grammarFillBlank }

class QuizQuestion {
  final int itemId;
  final String itemType; // 'kanji' atau 'grammar'
  final QuizType type;
  final String badge;
  final String prompt;
  final String? subPrompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  const QuizQuestion({
    required this.itemId,
    required this.itemType,
    required this.type,
    required this.badge,
    required this.prompt,
    this.subPrompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });
}

class QuizGenerator {
  static final Random _random = Random();

  static List<QuizQuestion> buildKanjiQuestions({
    required List<KanjiModel> targets,
    required List<KanjiModel> pool,
    required bool useKatakana,
    int maxQuestions = 10,
  }) {
    if (targets.isEmpty) return const [];
    final allPool = pool.length >= 4 ? pool : targets;
    final selected = targets.take(maxQuestions).toList();
    final questions = <QuizQuestion>[];

    for (int i = 0; i < selected.length; i++) {
      final item = selected[i];
      final askReading = i.isOdd && _primaryReading(item, useKatakana) != '-';

      if (askReading) {
        final correct = _primaryReading(item, useKatakana);
        final distractors = _pickDistinctStrings(
          pool: allPool
              .where((k) => k.id != item.id)
              .map((k) => _primaryReading(k, useKatakana))
              .where((r) => r != '-' && r != correct),
          count: 3,
        );
        final options = <String>[correct, ...distractors]..shuffle(_random);
        questions.add(
          QuizQuestion(
            itemId: item.id,
            itemType: 'kanji',
            type: QuizType.kanjiReading,
            badge: useKatakana ? 'Tebak Bacaan (Katakana)' : 'Tebak Bacaan (Hiragana)',
            prompt: item.character,
            subPrompt: 'Arti: ${item.meaning}',
            options: options,
            correctIndex: options.indexOf(correct),
            explanation:
                '${item.character} (${item.meaning}) • Kun: ${item.kunyomiHiragana} • On: ${item.onyomiHiragana}',
          ),
        );
      } else {
        final correct = item.meaning;
        final distractors = _pickDistinctStrings(
          pool: allPool
              .where((k) => k.id != item.id)
              .map((k) => k.meaning)
              .where((m) => m != '-' && m != correct),
          count: 3,
        );
        final options = <String>[correct, ...distractors]..shuffle(_random);
        questions.add(
          QuizQuestion(
            itemId: item.id,
            itemType: 'kanji',
            type: QuizType.kanjiMeaning,
            badge: 'Tebak Arti Kanji',
            prompt: item.character,
            subPrompt: 'Contoh: ${item.exampleWord} (${item.exampleReading})',
            options: options,
            correctIndex: options.indexOf(correct),
            explanation:
                '${item.character} = ${item.meaning}. Contoh: ${item.exampleWord} (${item.exampleMeaning})',
          ),
        );
      }
    }

    return questions;
  }

  static List<QuizQuestion> buildGrammarQuestions({
    required List<GrammarModel> targets,
    required List<GrammarModel> pool,
    int maxQuestions = 10,
  }) {
    if (targets.isEmpty) return const [];
    final allPool = pool.length >= 4 ? pool : targets;
    final selected = targets.take(maxQuestions).toList();
    final questions = <QuizQuestion>[];

    for (final item in selected) {
      final cleanToken = _extractCorePattern(item.pattern);
      final maskedSentence = (cleanToken.isNotEmpty && item.exampleJp.contains(cleanToken))
          ? item.exampleJp.replaceFirst(cleanToken, '（ ＿＿＿ ）')
          : item.exampleJp;

      final correct = item.pattern;
      final distractors = _pickDistinctStrings(
        pool: allPool
            .where((g) => g.id != item.id)
            .map((g) => g.pattern)
            .where((p) => p != '-' && p != correct),
        count: 3,
      );
      final options = <String>[correct, ...distractors]..shuffle(_random);

      questions.add(
        QuizQuestion(
          itemId: item.id,
          itemType: 'grammar',
          type: QuizType.grammarFillBlank,
          badge: 'Susun Pola Kalimat (${item.level})',
          prompt: maskedSentence,
          subPrompt: 'Arti: ${item.exampleId}',
          options: options,
          correctIndex: options.indexOf(correct),
          explanation:
              '${item.pattern} — ${item.meaning}\nStruktur: ${item.structure}',
        ),
      );
    }

    return questions;
  }

  static String _primaryReading(KanjiModel k, bool useKatakana) {
    final kun = useKatakana ? k.kunyomiKatakana : k.kunyomiHiragana;
    final on = useKatakana ? k.onyomiKatakana : k.onyomiHiragana;
    if (kun != '-' && kun.trim().isNotEmpty) {
      return kun.split('・').first.trim();
    }
    if (on != '-' && on.trim().isNotEmpty) {
      return on.split('・').first.trim();
    }
    return '-';
  }

  static String _extractCorePattern(String pattern) {
    return pattern
        .replaceAll('〜', '')
        .replaceAll('～', '')
        .replaceAll('~', '')
        .replaceAll('・', '')
        .trim();
  }

  static List<String> _pickDistinctStrings({
    required Iterable<String> pool,
    required int count,
  }) {
    final unique = pool.toSet().toList()..shuffle(_random);
    return unique.take(count).toList();
  }
}
