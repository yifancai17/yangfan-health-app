import 'dart:convert';

class MoodRecord {
  final int? id;
  final int score;
  final List<String> tags;
  final String notes;
  final DateTime createdAt;

  const MoodRecord({
    this.id,
    required this.score,
    this.tags = const [],
    this.notes = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'score': score,
        'tags': jsonEncode(tags),
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory MoodRecord.fromMap(Map<String, dynamic> map) => MoodRecord(
        id: map['id'],
        score: map['score'],
        tags: _decodeList(map['tags']),
        notes: map['notes'] ?? '',
        createdAt: DateTime.parse(map['created_at']),
      );

  static List<String> _decodeList(dynamic v) {
    if (v == null) return [];
    try {
      return List<String>.from(jsonDecode(v as String) as List);
    } catch (_) {
      return [];
    }
  }
}
