import 'dart:convert';

class UpcomingAppointment {
  final int? id;
  final String date; // yyyy-MM-dd
  final String? time; // HH:mm, optional
  final String hospital;
  final String doctor;
  final String department;
  final List<String> reminderOptions; // follow-up reminder option keys
  final String? customReminderTime; // ISO datetime string (精确到分), optional
  final List<int> reminderNotificationIds; // scheduled notification base ids
  final String doctorQuestions; // 想问医生的 / 复诊备忘录
  final bool missed; // marked 未就诊 (did not attend) — stays in list, greyed
  final String notes;
  final DateTime createdAt;

  const UpcomingAppointment({
    this.id,
    required this.date,
    this.time,
    this.hospital = '',
    this.doctor = '',
    this.department = '',
    this.reminderOptions = const [],
    this.customReminderTime,
    this.reminderNotificationIds = const [],
    this.doctorQuestions = '',
    this.missed = false,
    this.notes = '',
    required this.createdAt,
  });

  UpcomingAppointment copyWith({
    String? date,
    String? time,
    String? hospital,
    String? doctor,
    String? department,
    List<String>? reminderOptions,
    String? customReminderTime,
    bool clearCustomReminderTime = false,
    List<int>? reminderNotificationIds,
    String? doctorQuestions,
    bool? missed,
    String? notes,
  }) =>
      UpcomingAppointment(
        id: id,
        date: date ?? this.date,
        time: time ?? this.time,
        hospital: hospital ?? this.hospital,
        doctor: doctor ?? this.doctor,
        department: department ?? this.department,
        reminderOptions: reminderOptions ?? this.reminderOptions,
        customReminderTime: clearCustomReminderTime ? null : (customReminderTime ?? this.customReminderTime),
        reminderNotificationIds: reminderNotificationIds ?? this.reminderNotificationIds,
        doctorQuestions: doctorQuestions ?? this.doctorQuestions,
        missed: missed ?? this.missed,
        notes: notes ?? this.notes,
        createdAt: createdAt,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'time': time,
        'hospital': hospital,
        'doctor': doctor,
        'department': department,
        'reminder_options': jsonEncode(reminderOptions),
        'custom_reminder_time': customReminderTime,
        'reminder_notification_ids': jsonEncode(reminderNotificationIds),
        'doctor_questions': doctorQuestions,
        'missed': missed ? 1 : 0,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  static List<String> _decodeOptions(dynamic raw) {
    if (raw == null || (raw is String && raw.isEmpty)) return const [];
    try {
      return (jsonDecode(raw as String) as List).map((e) => e.toString()).toList();
    } catch (_) {
      return const [];
    }
  }

  static List<int> _decodeIds(dynamic raw) {
    if (raw == null || (raw is String && raw.isEmpty)) return const [];
    try {
      return (jsonDecode(raw as String) as List).map((e) => (e as num).toInt()).toList();
    } catch (_) {
      return const [];
    }
  }

  factory UpcomingAppointment.fromMap(Map<String, dynamic> map) => UpcomingAppointment(
        id: map['id'],
        date: map['date'],
        time: map['time'],
        hospital: map['hospital'] ?? '',
        doctor: map['doctor'] ?? '',
        department: map['department'] ?? '',
        reminderOptions: _decodeOptions(map['reminder_options']),
        customReminderTime: map['custom_reminder_time'],
        reminderNotificationIds: _decodeIds(map['reminder_notification_ids']),
        doctorQuestions: map['doctor_questions'] ?? '',
        missed: (map['missed'] ?? 0) == 1,
        notes: map['notes'] ?? '',
        createdAt: DateTime.parse(map['created_at']),
      );
}
