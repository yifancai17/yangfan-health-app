import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/sleep_record.dart';

class SleepProvider extends ChangeNotifier {
  List<SleepRecord> _records = [];
  List<SleepRecord> get records => _records;

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('sleep_records', orderBy: 'date DESC');
    _records = rows.map(SleepRecord.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(SleepRecord record) async {
    final id = await DatabaseHelper.instance.insert('sleep_records', record.toMap());
    _records.insert(0, SleepRecord.fromMap({...record.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('sleep_records', where: 'id = ?', whereArgs: [id]);
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  List<SleepRecord> getLastNDays(int days) {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    final cutoffStr = '${cutoff.year}-${cutoff.month.toString().padLeft(2,'0')}-${cutoff.day.toString().padLeft(2,'0')}';
    return _records.where((r) => r.date.compareTo(cutoffStr) >= 0).toList();
  }
}
