import 'dart:convert';

class Appointment {
  final int? id;
  final String date;
  final String hospital;
  final String department;
  final String doctor;
  final String diagnosis;
  final String prescription;
  final String? nextAppointmentDate;
  final String? nextAppointmentTime;
  final List<String> reminderOptions; // follow-up reminder option keys
  final String? customReminderTime; // ISO datetime string (精确到分), optional
  final List<int> reminderNotificationIds; // scheduled notification base ids
  final String doctorQuestions; // 想问医生的 / 复诊备忘录
  final bool nextAppointmentSet; // 设置下次复诊 used once → button disabled
  final String notes;
  final DateTime createdAt;

  const Appointment({
    this.id,
    required this.date,
    required this.hospital,
    this.department = '',
    this.doctor = '',
    this.diagnosis = '',
    this.prescription = '',
    this.nextAppointmentDate,
    this.nextAppointmentTime,
    this.reminderOptions = const [],
    this.customReminderTime,
    this.reminderNotificationIds = const [],
    this.doctorQuestions = '',
    this.nextAppointmentSet = false,
    this.notes = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'hospital': hospital,
        'department': department,
        'doctor': doctor,
        'diagnosis': diagnosis,
        'prescription': prescription,
        'next_appointment_date': nextAppointmentDate,
        'next_appointment_time': nextAppointmentTime,
        'reminder_options': jsonEncode(reminderOptions),
        'custom_reminder_time': customReminderTime,
        'reminder_notification_ids': jsonEncode(reminderNotificationIds),
        'doctor_questions': doctorQuestions,
        'next_appointment_set': nextAppointmentSet ? 1 : 0,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  Appointment copyWith({
    String? nextAppointmentDate,
    String? nextAppointmentTime,
    List<String>? reminderOptions,
    String? customReminderTime,
    bool clearCustomReminderTime = false,
    List<int>? reminderNotificationIds,
    String? doctorQuestions,
    bool? nextAppointmentSet,
  }) =>
      Appointment(
        id: id,
        date: date,
        hospital: hospital,
        department: department,
        doctor: doctor,
        diagnosis: diagnosis,
        prescription: prescription,
        nextAppointmentDate: nextAppointmentDate ?? this.nextAppointmentDate,
        nextAppointmentTime: nextAppointmentTime ?? this.nextAppointmentTime,
        reminderOptions: reminderOptions ?? this.reminderOptions,
        customReminderTime: clearCustomReminderTime ? null : (customReminderTime ?? this.customReminderTime),
        reminderNotificationIds: reminderNotificationIds ?? this.reminderNotificationIds,
        doctorQuestions: doctorQuestions ?? this.doctorQuestions,
        nextAppointmentSet: nextAppointmentSet ?? this.nextAppointmentSet,
        notes: notes,
        createdAt: createdAt,
      );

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

  factory Appointment.fromMap(Map<String, dynamic> map) => Appointment(
        id: map['id'],
        date: map['date'],
        hospital: map['hospital'],
        department: map['department'] ?? '',
        doctor: map['doctor'] ?? '',
        diagnosis: map['diagnosis'] ?? '',
        prescription: map['prescription'] ?? '',
        nextAppointmentDate: map['next_appointment_date'],
        nextAppointmentTime: map['next_appointment_time'],
        reminderOptions: _decodeOptions(map['reminder_options']),
        customReminderTime: map['custom_reminder_time'],
        reminderNotificationIds: _decodeIds(map['reminder_notification_ids']),
        doctorQuestions: map['doctor_questions'] ?? '',
        nextAppointmentSet: (map['next_appointment_set'] ?? 0) == 1,
        notes: map['notes'] ?? '',
        createdAt: DateTime.parse(map['created_at']),
      );
}
