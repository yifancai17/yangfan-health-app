import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/database_helper.dart';
import '../models/user_profile.dart';

class UserProvider extends ChangeNotifier {
  UserProfile? _profile;
  bool _onboardingComplete = false;

  UserProfile? get profile => _profile;
  bool get onboardingComplete => _onboardingComplete;
  String get nickname => _profile?.nickname ?? '帆儿';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _onboardingComplete = prefs.getBool('onboarding_complete') ?? false;

    if (_onboardingComplete) {
      await _loadProfile();
    }
    notifyListeners();
  }

  Future<void> _loadProfile() async {
    final rows = await DatabaseHelper.instance.query('user_profile', limit: 1);
    if (rows.isNotEmpty) {
      _profile = UserProfile.fromMap(rows.first);
    }
  }

  Future<void> saveProfile(UserProfile profile) async {
    final db = DatabaseHelper.instance;
    if (profile.id == null) {
      final id = await db.insert('user_profile', profile.toMap());
      _profile = UserProfile.fromMap({...profile.toMap(), 'id': id});
    } else {
      await db.update('user_profile', profile.toMap(), where: 'id = ?', whereArgs: [profile.id]);
      _profile = profile;
    }
    notifyListeners();
  }

  Future<void> completeOnboarding(UserProfile profile) async {
    await saveProfile(profile);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_complete', true);
    _onboardingComplete = true;
    notifyListeners();
  }

  /// Clears all health record data while keeping the user profile and
  /// app preferences intact.
  Future<void> clearRecordData() async {
    await DatabaseHelper.instance.clearRecordData();
    notifyListeners();
  }
}
