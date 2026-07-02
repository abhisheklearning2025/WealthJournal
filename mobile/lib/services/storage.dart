import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

/// Persistence layer — stores the whole AppState as one JSON string.
class StorageService {
  static const String key = 'networth.v1';
  final SharedPreferences prefs;
  StorageService(this.prefs);

  static Future<StorageService> create() async {
    final p = await SharedPreferences.getInstance();
    return StorageService(p);
  }

  AppState? read() {
    final raw = prefs.getString(key);
    if (raw == null) return null;
    try {
      return AppState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(AppState state) async {
    await prefs.setString(key, jsonEncode(state.toJson()));
  }

  Future<void> wipe() async {
    await prefs.remove(key);
  }
}
