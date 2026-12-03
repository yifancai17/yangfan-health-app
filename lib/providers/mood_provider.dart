import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/mood_record.dart';

class MoodProvider extends ChangeNotifier {
  List<MoodRecord> _records = [];

  List<MoodRecord> get records => _records;

  List<MoodRecord> get todayRecords {
    final today = DateTime.now();
    final todayStr = '${today.year}-${today.month.toString().padLeft(2,'0')}-${today.day.toString().padLeft(2,'0')}';
    return _records.where((r) {
      final d = r.createdAt;
      final s = '${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
      return s == todayStr;
    }).toList();
  }

  double? get todayAverageScore {
    final today = todayRecords;
    if (today.isEmpty) return null;
    return today.map((r) => r.score).reduce((a, b) => a + b) / today.length;
  }

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('mood_records', orderBy: 'created_at DESC');
    _records = rows.map(MoodRecord.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(MoodRecord record) async {
    final id = await DatabaseHelper.instance.insert('mood_records', record.toMap());
    _records.insert(0, MoodRecord.fromMap({...record.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('mood_records', where: 'id = ?', whereArgs: [id]);
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  List<MoodRecord> getLastNDays(int days) {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    return _records.where((r) => r.createdAt.isAfter(cutoff)).toList();
  }
}
