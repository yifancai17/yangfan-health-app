class DreamRecord {
  final int? id;
  final String date;
  final String content;
  final String emotionTag;
  final DateTime createdAt;

  const DreamRecord({
    this.id,
    required this.date,
    required this.content,
    required this.emotionTag,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'content': content,
        'emotion_tag': emotionTag,
        'created_at': createdAt.toIso8601String(),
      };

  factory DreamRecord.fromMap(Map<String, dynamic> map) => DreamRecord(
        id: map['id'],
        date: map['date'],
        content: map['content'],
        emotionTag: map['emotion_tag'],
        createdAt: DateTime.parse(map['created_at']),
      );
}
