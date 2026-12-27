class SrsResult {
  final int repetitions;
  final int intervalDays;
  final double easeFactor;
  final DateTime nextReviewDate;

  const SrsResult({
    required this.repetitions,
    required this.intervalDays,
    required this.easeFactor,
    required this.nextReviewDate,
  });
}

/// Implementasi algoritma SM-2 sederhana untuk self-paced learning.
/// [quality]: 0-5 (0-2 = lupa/salah, 3 = sulit, 4 = baik, 5 = sangat mudah)
class SrsAlgorithm {
  static SrsResult calculate({
    required int quality,
    required int previousRepetitions,
    required int previousIntervalDays,
    required double previousEaseFactor,
  }) {
    int repetitions;
    int intervalDays;
    double easeFactor = previousEaseFactor;

    if (quality < 3) {
      repetitions = 0;
      intervalDays = 1;
    } else {
      if (previousRepetitions == 0) {
        intervalDays = 1;
      } else if (previousRepetitions == 1) {
        intervalDays = 6;
      } else {
        intervalDays = (previousIntervalDays * previousEaseFactor).round();
      }
      repetitions = previousRepetitions + 1;
    }

    easeFactor = previousEaseFactor +
        (0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02));
    if (easeFactor < 1.3) {
      easeFactor = 1.3;
    }

    final nextReviewDate = DateTime.now().add(Duration(days: intervalDays));

    return SrsResult(
      repetitions: repetitions,
      intervalDays: intervalDays,
      easeFactor: easeFactor,
      nextReviewDate: nextReviewDate,
    );
  }
}
