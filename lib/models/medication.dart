class Medication {
  final int? id;
  final String name;
  final String dosage;
  final String unit;
  final String notes;
  final String medicationType; // 'prescription' | 'supplement'
  final DateTime createdAt;

  const Medication({
    this.id,
    required this.name,
    required this.dosage,
    required this.unit,
    this.notes = '',
    this.medicationType = 'prescription',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'dosage': dosage,
        'unit': unit,
        'notes': notes,
        'medication_type': medicationType,
        'created_at': createdAt.toIso8601String(),
      };

  factory Medication.fromMap(Map<String, dynamic> map) => Medication(
        id: map['id'],
        name: map['name'],
        dosage: map['dosage'],
        unit: map['unit'],
        notes: map['notes'] ?? '',
        medicationType: map['medication_type'] ?? 'prescription',
        createdAt: DateTime.parse(map['created_at']),
      );
}

class MedicationSchedule {
  final int? id;
  final int medicationId;
  final String scheduledTime;
  final int reminderOffsetMinutes; // minutes before scheduledTime to notify
  final int? notificationId; // local-notification id for this slot

  const MedicationSchedule({
    this.id,
    required this.medicationId,
    required this.scheduledTime,
    this.reminderOffsetMinutes = 0,
    this.notificationId,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'medication_id': medicationId,
        'scheduled_time': scheduledTime,
        'reminder_offset_minutes': reminderOffsetMinutes,
        'notification_id': notificationId,
      };

  factory MedicationSchedule.fromMap(Map<String, dynamic> map) => MedicationSchedule(
        id: map['id'],
        medicationId: map['medication_id'],
        scheduledTime: map['scheduled_time'],
        reminderOffsetMinutes: map['reminder_offset_minutes'] ?? 0,
        notificationId: map['notification_id'],
      );
}

class MedicationRecord {
  final int? id;
  final int medicationId;
  final String scheduledTime;
  final String? actualTime;
  final String status; // 'taken' | 'delayed' | 'early' | 'not_taken'
  final String date;
  final String notes;
  // Snapshots captured when the record was created. Historical 服药记录 display
  // from these, NOT from the live medications table, so editing a medication's
  // name/dosage/time later never changes past records.
  final String recordedMedicationName;
  final String recordedDosage;
  final String recordedUnit;
  final String recordedScheduledTime;
  final String recordedDate;
  final String recordedStatus;

  const MedicationRecord({
    this.id,
    required this.medicationId,
    required this.scheduledTime,
    this.actualTime,
    required this.status,
    required this.date,
    this.notes = '',
    this.recordedMedicationName = '',
    this.recordedDosage = '',
    this.recordedUnit = '',
    this.recordedScheduledTime = '',
    this.recordedDate = '',
    this.recordedStatus = '',
  });

  /// Display values: the snapshot if present, else the live/operative field.
  String get displayTime => recordedScheduledTime.isNotEmpty ? recordedScheduledTime : scheduledTime;
  String get displayDate => recordedDate.isNotEmpty ? recordedDate : date;
  String get displayStatus => recordedStatus.isNotEmpty ? recordedStatus : status;

  Map<String, dynamic> toMap() => {
        'id': id,
        'medication_id': medicationId,
        'scheduled_time': scheduledTime,
        'actual_time': actualTime,
        'status': status,
        'date': date,
        'notes': notes,
        'recorded_medication_name': recordedMedicationName,
        'recorded_dosage': recordedDosage,
        'recorded_unit': recordedUnit,
        'recorded_scheduled_time': recordedScheduledTime,
        'recorded_date': recordedDate,
        'recorded_status': recordedStatus,
      };

  factory MedicationRecord.fromMap(Map<String, dynamic> map) => MedicationRecord(
        id: map['id'],
        medicationId: map['medication_id'],
        scheduledTime: map['scheduled_time'],
        actualTime: map['actual_time'],
        status: map['status'],
        date: map['date'],
        notes: map['notes'] ?? '',
        recordedMedicationName: map['recorded_medication_name'] ?? '',
        recordedDosage: map['recorded_dosage'] ?? '',
        recordedUnit: map['recorded_unit'] ?? '',
        recordedScheduledTime: map['recorded_scheduled_time'] ?? '',
        recordedDate: map['recorded_date'] ?? '',
        recordedStatus: map['recorded_status'] ?? '',
      );
}
