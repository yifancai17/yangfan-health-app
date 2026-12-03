class CompulsiveBehaviorRecord {
  final int? id;
  final String date;
  final int distressLevel;
  final String content;
  final DateTime createdAt;

  const CompulsiveBehaviorRecord({
    this.id,
    required this.date,
    required this.distressLevel,
    this.content = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'distress_level': distressLevel,
        'content': content,
        'created_at': createdAt.toIso8601String(),
      };

  factory CompulsiveBehaviorRecord.fromMap(Map<String, dynamic> map) => CompulsiveBehaviorRecord(
        id: map['id'],
        date: map['date'],
        distressLevel: map['distress_level'],
        content: map['content'] ?? '',
        createdAt: DateTime.parse(map['created_at']),
      );
}

class ObsessiveThoughtRecord {
  final int? id;
  final String date;
  final int distressLevel;
  final String content;
  final DateTime createdAt;

  const ObsessiveThoughtRecord({
    this.id,
    required this.date,
    required this.distressLevel,
    this.content = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'distress_level': distressLevel,
        'content': content,
        'created_at': createdAt.toIso8601String(),
      };

  factory ObsessiveThoughtRecord.fromMap(Map<String, dynamic> map) => ObsessiveThoughtRecord(
        id: map['id'],
        date: map['date'],
        distressLevel: map['distress_level'],
        content: map['content'] ?? '',
        createdAt: DateTime.parse(map['created_at']),
      );
}
