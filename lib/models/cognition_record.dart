class CognitionRecord {
  final int? id;
  final String date;
  final int score;
  final String content;
  final DateTime createdAt;

  const CognitionRecord({
    this.id,
    required this.date,
    required this.score,
    this.content = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'score': score,
        'content': content,
        'created_at': createdAt.toIso8601String(),
      };

  factory CognitionRecord.fromMap(Map<String, dynamic> map) => CognitionRecord(
        id: map['id'],
        date: map['date'],
        score: map['score'],
        content: map['content'] ?? '',
        createdAt: DateTime.parse(map['created_at']),
      );
}
