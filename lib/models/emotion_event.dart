import 'dart:convert';

class EmotionEvent {
  final int? id;
  final String date;
  final List<String> eventTypes;
  final int intensity;
  final int? durationMinutes;
  final List<String> copingMethods;
  final String content;
  final DateTime createdAt;

  const EmotionEvent({
    this.id,
    required this.date,
    this.eventTypes = const [],
    required this.intensity,
    this.durationMinutes,
    this.copingMethods = const [],
    this.content = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'event_types': jsonEncode(eventTypes),
        'intensity': intensity,
        'duration_minutes': durationMinutes,
        'coping_methods': jsonEncode(copingMethods),
        'content': content,
        'created_at': createdAt.toIso8601String(),
      };

  factory EmotionEvent.fromMap(Map<String, dynamic> map) => EmotionEvent(
        id: map['id'],
        date: map['date'],
        eventTypes: _decodeList(map['event_types']),
        intensity: map['intensity'],
        durationMinutes: map['duration_minutes'],
        copingMethods: _decodeList(map['coping_methods']),
        content: map['content'] ?? '',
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
