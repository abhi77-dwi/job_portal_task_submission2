import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class PreferencesManager {
  static const TOKEN = "token";
  static const USER_ID = "user_id";
  static const SKILL_PARAMS = "skill_params";
  static const USER_TYPE = "user_type";
  static const USER_NAME = "user_name";
  static const USER_EMAIL = "user_email";
  static const UNIVERSITY_PROFILE = "university_profile";

  static PreferencesManager get instance => _instance;
  static final PreferencesManager _instance = PreferencesManager._internal();

  late final SharedPreferences _prefs;

  PreferencesManager._internal();

  static Future<PreferencesManager> create(SharedPreferences prefs) async {
    _instance._prefs = prefs;
    return _instance;
  }

  Future<void> setString(String key, String value) async => await _prefs.setString(key, value);
  String? getString(String key) => _prefs.getString(key);

  Future<void> setToken(String tkn) async => await _prefs.setString(TOKEN, tkn);
  String? getToken() => _prefs.getString(TOKEN);

  Future<void> setUserId(String user_id) async => await _prefs.setString(USER_ID, user_id);
  String? getUserId() => _prefs.getString(USER_ID);

  Future<void> setUserType(String user_type) async => await _prefs.setString(USER_TYPE, user_type);
  String? getUserType() => _prefs.getString(USER_TYPE);

  Future<void> setSkillParams(Map<String, dynamic> skillParams) async =>
      await _prefs.setString(SKILL_PARAMS, jsonEncode(skillParams));
  String? getSkillParams() => _prefs.getString(SKILL_PARAMS);

  Future<void> setUniversityProfile(Map<String, dynamic> profile) async =>
      await _prefs.setString(UNIVERSITY_PROFILE, jsonEncode(profile));
  Map<String, dynamic>? getUniversityProfile() {
    final profileString = _prefs.getString(UNIVERSITY_PROFILE);
    return profileString != null ? jsonDecode(profileString) : null;
  }

  Future<void> clearAll() async => await _prefs.clear();

  /// ✅ Proper remove method
  Future<void> remove(String key) async => await _prefs.remove(key);

  int getProfileStatus() => _prefs.getInt('profile_status') ?? 0;
  void setProfileStatus(int status) => _prefs.setInt('profile_status', status);

  void clear(String skill_params) {}
}
