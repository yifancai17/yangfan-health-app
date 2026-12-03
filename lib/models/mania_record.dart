class ManiaRecord {
  final int? id;
  final String date;
  final int energyScore;
  final int euphoriaScore;
  final String sleepReduction;
  final String racingThoughts;
  final String impulsiveBehavior;
  final DateTime createdAt;

  const ManiaRecord({
    this.id,
    required this.date,
    required this.energyScore,
    required this.euphoriaScore,
    required this.sleepReduction,
    this.racingThoughts = '',
    this.impulsiveBehavior = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'energy_score': energyScore,
        'euphoria_score': euphoriaScore,
        'sleep_reduction': sleepReduction,
        'racing_thoughts': racingThoughts,
        'impulsive_behavior': impulsiveBehavior,
        'created_at': createdAt.toIso8601String(),
      };

  factory ManiaRecord.fromMap(Map<String, dynamic> map) => ManiaRecord(
        id: map['id'],
        date: map['date'],
        energyScore: map['energy_score'],
        euphoriaScore: map['euphoria_score'],
        sleepReduction: map['sleep_reduction'],
        racingThoughts: map['racing_thoughts'] ?? '',
        impulsiveBehavior: map['impulsive_behavior'] ?? '',
        createdAt: DateTime.parse(map['created_at']),
      );
}
