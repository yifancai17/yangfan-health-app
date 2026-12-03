class FocusRecord {
  final int? id;
  final String date;
  final int focusScore;
  final String taskCompletion;
  final int? distractionCount;
  final String notes;
  final DateTime createdAt;

  const FocusRecord({
    this.id,
    required this.date,
    required this.focusScore,
    required this.taskCompletion,
    this.distractionCount,
    this.notes = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'focus_score': focusScore,
        'task_completion': taskCompletion,
        'distraction_count': distractionCount,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory FocusRecord.fromMap(Map<String, dynamic> map) => FocusRecord(
        id: map['id'],
        date: map['date'],
        focusScore: map['focus_score'],
        taskCompletion: map['task_completion'],
        distractionCount: map['distraction_count'],
        notes: map['notes'] ?? '',
        createdAt: DateTime.parse(map['created_at']),
      );
}
