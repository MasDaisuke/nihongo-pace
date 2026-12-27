class UserStatsModel {
  final int id;
  final int xp;
  final int streakDays;
  final DateTime? lastStudyDate;

  const UserStatsModel({
    this.id = 1,
    required this.xp,
    required this.streakDays,
    this.lastStudyDate,
  });

  static const int xpPerLevel = 100;

  int get playerLevel => (xp ~/ xpPerLevel) + 1;
  int get xpInCurrentLevel => xp % xpPerLevel;
  double get levelProgress => xpInCurrentLevel / xpPerLevel;

  factory UserStatsModel.initial() {
    return const UserStatsModel(
      id: 1,
      xp: 0,
      streakDays: 0,
      lastStudyDate: null,
    );
  }

  factory UserStatsModel.fromMap(Map<String, dynamic> map) {
    final lastDateRaw = map['last_study_date'] as String?;
    return UserStatsModel(
      id: map['id'] as int,
      xp: map['xp'] as int,
      streakDays: map['streak_days'] as int,
      lastStudyDate:
          lastDateRaw != null && lastDateRaw.isNotEmpty ? DateTime.parse(lastDateRaw) : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'xp': xp,
      'streak_days': streakDays,
      'last_study_date': lastStudyDate?.toIso8601String(),
    };
  }

  UserStatsModel copyWith({
    int? id,
    int? xp,
    int? streakDays,
    DateTime? lastStudyDate,
  }) {
    return UserStatsModel(
      id: id ?? this.id,
      xp: xp ?? this.xp,
      streakDays: streakDays ?? this.streakDays,
      lastStudyDate: lastStudyDate ?? this.lastStudyDate,
    );
  }
}
