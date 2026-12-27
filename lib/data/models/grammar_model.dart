class GrammarModel {
  final int id;
  final String level;
  final String pattern;
  final String meaning;
  final String structure;
  final String exampleJp;
  final String exampleReading;
  final String exampleId;

  const GrammarModel({
    required this.id,
    required this.level,
    required this.pattern,
    required this.meaning,
    required this.structure,
    required this.exampleJp,
    required this.exampleReading,
    required this.exampleId,
  });

  factory GrammarModel.fromMap(Map<String, dynamic> map) {
    return GrammarModel(
      id: map['id'] as int,
      level: map['level'] as String,
      pattern: map['pattern'] as String,
      meaning: map['meaning'] as String,
      structure: map['structure'] as String,
      exampleJp: map['example_jp'] as String,
      exampleReading: map['example_reading'] as String,
      exampleId: map['example_id'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'level': level,
      'pattern': pattern,
      'meaning': meaning,
      'structure': structure,
      'example_jp': exampleJp,
      'example_reading': exampleReading,
      'example_id': exampleId,
    };
  }
}
