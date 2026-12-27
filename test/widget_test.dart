import 'package:flutter_test/flutter_test.dart';

import 'package:nihongopace/core/services/wallpaper_service.dart';
import 'package:nihongopace/core/utils/srs_algorithm.dart';
import 'package:nihongopace/data/models/kanji_model.dart';

void main() {
  group('SrsAlgorithm (SM-2)', () {
    test('increases repetitions and interval on correct review', () {
      final first = SrsAlgorithm.calculate(
        quality: 5,
        previousRepetitions: 0,
        previousIntervalDays: 1,
        previousEaseFactor: 2.5,
      );
      expect(first.repetitions, 1);
      expect(first.intervalDays, 1);

      final second = SrsAlgorithm.calculate(
        quality: 5,
        previousRepetitions: first.repetitions,
        previousIntervalDays: first.intervalDays,
        previousEaseFactor: first.easeFactor,
      );
      expect(second.repetitions, 2);
      expect(second.intervalDays, 6);
    });

    test('resets repetitions on failed review', () {
      final failed = SrsAlgorithm.calculate(
        quality: 1,
        previousRepetitions: 4,
        previousIntervalDays: 18,
        previousEaseFactor: 2.5,
      );
      expect(failed.repetitions, 0);
      expect(failed.intervalDays, 1);
    });
  });

  group('WallpaperService formatting & kana conversion', () {
    const sampleKanji = KanjiModel(
      id: 82,
      level: 'N4',
      character: '力',
      meaning: 'tenaga, kekuatan',
      kunyomiHiragana: 'ちから',
      kunyomiKatakana: 'チカラ',
      onyomiHiragana: 'りょく・りき',
      onyomiKatakana: 'リョク・リキ',
      exampleWord: '有力',
      exampleReading: 'ゆうりょく',
      exampleMeaning: 'berpengaruh, kuat',
    );

    test('converts hiragana and katakana to romaji accurately', () {
      expect(WallpaperService.kanaToRomaji('やま'), 'yama');
      expect(WallpaperService.kanaToRomaji('ヤマ'), 'yama');
      expect(WallpaperService.kanaToRomaji('ちから'), 'chikara');
      expect(WallpaperService.kanaToRomaji('ゆうりょく'), 'yuuryoku');
    });

    test('detects kotoba containing kanji and formats display lines', () {
      expect(WallpaperService.hasKotobaWithKanji(sampleKanji), isTrue);
      const settings = WallpaperSettings(
        readingType: WallpaperReadingType.kunyomi,
        kanaScript: WallpaperKanaScript.hiragana,
      );
      expect(
        WallpaperService.buildDisplayReading(sampleKanji, settings),
        'chikara ・ ちから',
      );
      expect(
        WallpaperService.buildDisplayReading(
          sampleKanji,
          settings,
          asKotoba: true,
        ),
        'yuuryoku ・ ゆうりょく',
      );
      expect(
        WallpaperService.buildPrimaryGlyph(sampleKanji, asKotoba: true),
        '有力',
      );
    });
  });
}
