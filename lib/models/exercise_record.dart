class ExerciseRecord {
  final int? id;
  final String date;
  final String type;
  final int durationMinutes;
  final String notes;
  final DateTime createdAt;

  const ExerciseRecord({
    this.id,
    required this.date,
    required this.type,
    required this.durationMinutes,
    this.notes = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'type': type,
        'duration_minutes': durationMinutes,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory ExerciseRecord.fromMap(Map<String, dynamic> map) => ExerciseRecord(
        id: map['id'],
        date: map['date'],
        type: map['type'],
        durationMinutes: map['duration_minutes'],
        notes: map['notes'] ?? '',
        createdAt: DateTime.parse(map['created_at']),
      );
}
