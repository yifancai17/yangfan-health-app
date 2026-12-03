import 'dart:convert';

class DiaryEntry {
  final int? id;
  final String content;
  final int? moodScore;
  final List<String> moodTags;
  final List<String> imagePaths;
  final DateTime createdAt;
  final DateTime updatedAt;

  const DiaryEntry({
    this.id,
    required this.content,
    this.moodScore,
    this.moodTags = const [],
    this.imagePaths = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'content': content,
        'mood_score': moodScore,
        'mood_tags': jsonEncode(moodTags),
        'image_paths': jsonEncode(imagePaths),
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory DiaryEntry.fromMap(Map<String, dynamic> map) => DiaryEntry(
        id: map['id'],
        content: map['content'],
        moodScore: map['mood_score'],
        moodTags: _decodeList(map['mood_tags']),
        imagePaths: _decodeList(map['image_paths']),
        createdAt: DateTime.parse(map['created_at']),
        updatedAt: DateTime.parse(map['updated_at']),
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
