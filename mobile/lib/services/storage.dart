import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

/// Persistence layer — stores the whole AppState as one JSON string.
class StorageService {
  static const String key = 'networth.v1';
  static const String corruptKey = 'networth.v1.corrupt';
  static const String preImportKey = 'networth.v1.pre_import';
  final SharedPreferences prefs;
  StorageService(this.prefs);

  /// Set by [read] when the stored blob couldn't be parsed and was
  /// preserved under [corruptKey] instead of being silently discarded.
  bool corruptionDetected = false;

  static Future<StorageService> create() async {
    final p = await SharedPreferences.getInstance();
    return StorageService(p);
  }

  Future<AppState?> read() async {
    final raw = prefs.getString(key);
    if (raw == null) return null;
    try {
      return AppState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      corruptionDetected = true;
      await prefs.setString(corruptKey, raw);
      return null;
    }
  }

  Future<void> write(AppState state) async {
    await prefs.setString(key, jsonEncode(state.toJson()));
  }

  Future<void> wipe() async {
    await prefs.remove(key);
  }

  /// Snapshots the current state under a separate key right before an
  /// import overwrites it, so a bad import can be recovered from.
  Future<void> backupBeforeImport(AppState state) async {
    await prefs.setString(preImportKey, jsonEncode(state.toJson()));
  }
}
