class KanjiModel {
  final int id;
  final String level;
  final String character;
  final String meaning;
  final String kunyomiHiragana;
  final String kunyomiKatakana;
  final String onyomiHiragana;
  final String onyomiKatakana;
  final String exampleWord;
  final String exampleReading;
  final String exampleMeaning;

  const KanjiModel({
    required this.id,
    required this.level,
    required this.character,
    required this.meaning,
    required this.kunyomiHiragana,
    required this.kunyomiKatakana,
    required this.onyomiHiragana,
    required this.onyomiKatakana,
    required this.exampleWord,
    required this.exampleReading,
    required this.exampleMeaning,
  });

  factory KanjiModel.fromMap(Map<String, dynamic> map) {
    return KanjiModel(
      id: map['id'] as int,
      level: map['level'] as String,
      character: map['character'] as String,
      meaning: map['meaning'] as String,
      kunyomiHiragana: map['kunyomi_hiragana'] as String,
      kunyomiKatakana: map['kunyomi_katakana'] as String,
      onyomiHiragana: map['onyomi_hiragana'] as String,
      onyomiKatakana: map['onyomi_katakana'] as String,
      exampleWord: map['example_word'] as String,
      exampleReading: map['example_reading'] as String,
      exampleMeaning: map['example_meaning'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'level': level,
      'character': character,
      'meaning': meaning,
      'kunyomi_hiragana': kunyomiHiragana,
      'kunyomi_katakana': kunyomiKatakana,
      'onyomi_hiragana': onyomiHiragana,
      'onyomi_katakana': onyomiKatakana,
      'example_word': exampleWord,
      'example_reading': exampleReading,
      'example_meaning': exampleMeaning,
    };
  }
}
