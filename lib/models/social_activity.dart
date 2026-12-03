import 'dart:convert';

class SocialActivity {
  final int? id;
  final String date;
  final List<String> activityTypes;
  final int? peopleCount;
  final int moodScore;
  final String notes;
  final DateTime createdAt;

  const SocialActivity({
    this.id,
    required this.date,
    this.activityTypes = const [],
    this.peopleCount,
    required this.moodScore,
    this.notes = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'activity_types': jsonEncode(activityTypes),
        'people_count': peopleCount,
        'mood_score': moodScore,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory SocialActivity.fromMap(Map<String, dynamic> map) => SocialActivity(
        id: map['id'],
        date: map['date'],
        activityTypes: _decodeList(map['activity_types']),
        peopleCount: map['people_count'],
        moodScore: map['mood_score'],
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

class OutdoorActivity {
  final int? id;
  final String date;
  final String destination;
  final List<String> activityTypes;
  final String companion;
  final int moodScore;
  final String notes;
  final DateTime createdAt;

  const OutdoorActivity({
    this.id,
    required this.date,
    this.destination = '',
    this.activityTypes = const [],
    this.companion = '独自',
    required this.moodScore,
    this.notes = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'destination': destination,
        'activity_types': jsonEncode(activityTypes),
        'companion': companion,
        'mood_score': moodScore,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory OutdoorActivity.fromMap(Map<String, dynamic> map) => OutdoorActivity(
        id: map['id'],
        date: map['date'],
        destination: map['destination'] ?? '',
        activityTypes: _decodeList(map['activity_types']),
        companion: map['companion'] ?? '独自',
        moodScore: map['mood_score'],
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
