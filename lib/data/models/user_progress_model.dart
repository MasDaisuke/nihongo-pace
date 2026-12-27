class UserProgressModel {
  final int itemId;
  final String itemType; // 'kanji' atau 'grammar'
  final int repetitions;
  final int intervalDays;
  final double easeFactor;
  final DateTime nextReviewDate;

  const UserProgressModel({
    required this.itemId,
    required this.itemType,
    required this.repetitions,
    required this.intervalDays,
    required this.easeFactor,
    required this.nextReviewDate,
  });

  factory UserProgressModel.fromMap(Map<String, dynamic> map) {
    return UserProgressModel(
      itemId: map['item_id'] as int,
      itemType: map['item_type'] as String,
      repetitions: map['repetitions'] as int,
      intervalDays: map['interval_days'] as int,
      easeFactor: (map['ease_factor'] as num).toDouble(),
      nextReviewDate: DateTime.parse(map['next_review_date'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'item_id': itemId,
      'item_type': itemType,
      'repetitions': repetitions,
      'interval_days': intervalDays,
      'ease_factor': easeFactor,
      'next_review_date': nextReviewDate.toIso8601String(),
    };
  }
}
