import 'dart:convert';

class HallucinationRecord {
  final int? id;
  final String date;
  final List<String> types;
  final int severity;
  final String content;
  final DateTime createdAt;

  const HallucinationRecord({
    this.id,
    required this.date,
    this.types = const [],
    required this.severity,
    this.content = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'types': jsonEncode(types),
        'severity': severity,
        'content': content,
        'created_at': createdAt.toIso8601String(),
      };

  factory HallucinationRecord.fromMap(Map<String, dynamic> map) => HallucinationRecord(
        id: map['id'],
        date: map['date'],
        types: _decodeList(map['types']),
        severity: map['severity'],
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
