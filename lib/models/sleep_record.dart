class SleepRecord {
  final int? id;
  final String date;
  final String sleepTime;
  final String wakeTime;
  final int durationMinutes;
  final int earlyWake;
  final int qualityScore;
  final String notes;
  final DateTime createdAt;

  const SleepRecord({
    this.id,
    required this.date,
    required this.sleepTime,
    required this.wakeTime,
    required this.durationMinutes,
    this.earlyWake = 0,
    required this.qualityScore,
    this.notes = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'sleep_time': sleepTime,
        'wake_time': wakeTime,
        'duration_minutes': durationMinutes,
        'early_wake': earlyWake,
        'quality_score': qualityScore,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory SleepRecord.fromMap(Map<String, dynamic> map) => SleepRecord(
        id: map['id'],
        date: map['date'],
        sleepTime: map['sleep_time'],
        wakeTime: map['wake_time'],
        durationMinutes: map['duration_minutes'],
        earlyWake: map['early_wake'] ?? 0,
        qualityScore: map['quality_score'],
        notes: map['notes'] ?? '',
        createdAt: DateTime.parse(map['created_at']),
      );
}
