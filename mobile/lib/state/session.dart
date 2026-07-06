import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/sync.dart';
import 'providers.dart';

/* Device-level session: onboarding + cloud auth + sync preferences
   (mirror of web/lib/session.ts).

   Deliberately kept OUT of AppState so it never lands in an exported backup
   (no leaking your email) and so "already onboarded" is per-device, not
   per-dataset. Persisted under its own SharedPreferences key. */

const _sessionKey = 'networth.session.v1';

/// Overridden in main() with a concrete backend (MockSyncBackend by default).
final syncBackendProvider = Provider<SyncBackend>((ref) {
  throw UnimplementedError();
});

class SessionState {
  final bool onboarded;
  final CloudUser? user;
  final bool syncEnabled;
  final String syncStatus; // idle | syncing | ok | error
  final String? syncError;
  final String? lastSyncedAt;
  const SessionState({
    this.onboarded = false,
    this.user,
    this.syncEnabled = false,
    this.syncStatus = 'idle',
    this.syncError,
    this.lastSyncedAt,
  });

  SessionState copyWith({
    bool? onboarded,
    CloudUser? user,
    bool clearUser = false,
    bool? syncEnabled,
    String? syncStatus,
    String? syncError,
    bool clearError = false,
    String? lastSyncedAt,
  }) {
    return SessionState(
      onboarded: onboarded ?? this.onboarded,
      user: clearUser ? null : (user ?? this.user),
      syncEnabled: syncEnabled ?? this.syncEnabled,
      syncStatus: syncStatus ?? this.syncStatus,
      syncError: clearError ? null : (syncError ?? this.syncError),
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }
}

class SessionController extends StateNotifier<SessionState> {
  final SyncBackend backend;
  final SharedPreferences prefs;
  final Ref ref;
  bool _suppressPush = false;

  SessionController(this.backend, this.prefs, this.ref)
    : super(_load(prefs, backend)) {
    // Push local changes to the cloud when signed in + enabled. Registered as
    // a callback so the data controller has no dependency on the sync layer.
    ref.read(appControllerProvider.notifier).onLocalChange = _syncAfterChange;
    // On load, if sync is on and we have an account, pull any newer cloud copy.
    if (state.user != null && state.syncEnabled) {
      Future.microtask(() => syncNow().catchError((_) {}));
    }
  }

  static SessionState _load(SharedPreferences prefs, SyncBackend backend) {
    var onboarded = false;
    var syncEnabled = false;
    String? lastSyncedAt;
    final raw = prefs.getString(_sessionKey);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map;
        onboarded = j['onboarded'] == true;
        syncEnabled = j['syncEnabled'] == true;
        lastSyncedAt = j['lastSyncedAt'] as String?;
      } catch (_) {}
    }
    final user = backend.restore();
    return SessionState(
      onboarded: onboarded,
      user: user,
      syncEnabled: syncEnabled,
      lastSyncedAt: lastSyncedAt,
    );
  }

  Future<void> _persist() async {
    await prefs.setString(
      _sessionKey,
      jsonEncode({
        'onboarded': state.onboarded,
        'syncEnabled': state.syncEnabled,
        'lastSyncedAt': state.lastSyncedAt,
      }),
    );
  }

  void completeOnboarding() {
    state = state.copyWith(onboarded: true);
    _persist();
  }

  void resetOnboarding() {
    state = state.copyWith(onboarded: false);
    _persist();
  }

  Future<void> signIn(String email, String password) async {
    final user = await backend.signInWithPassword(email, password);
    state = state.copyWith(user: user);
  }

  Future<void> signInWithProvider(String provider) async {
    final user = await backend.signInWithProvider(provider);
    state = state.copyWith(user: user);
  }

  Future<void> signOut() async {
    await backend.signOut();
    state = state.copyWith(
      clearUser: true,
      syncEnabled: false,
      syncStatus: 'idle',
      clearError: true,
    );
    await _persist();
  }

  Future<void> setSyncEnabled(bool v) async {
    if (v && state.user == null) {
      throw Exception('Sign in first to turn on sync.');
    }
    state = state.copyWith(syncEnabled: v);
    await _persist();
    if (v) {
      await syncNow();
    } else {
      state = state.copyWith(syncStatus: 'idle');
    }
  }

  /// Reconcile with the cloud via a per-record merge and adopt the result.
  /// The backend does the read-merge-write atomically, so no device's edits are
  /// lost and deletions propagate (see services/merge.dart).
  Future<void> syncNow() async {
    if (state.user == null) throw Exception('Not signed in.');
    if (!state.syncEnabled) return;
    state = state.copyWith(syncStatus: 'syncing', clearError: true);
    try {
      final ctl = ref.read(appControllerProvider.notifier);
      final merged = await backend.sync(ctl.appState);
      _suppressPush = true;
      try {
        ctl.replaceState(merged);
      } finally {
        _suppressPush = false;
      }
      state = state.copyWith(syncStatus: 'ok', lastSyncedAt: todayISO());
      await _persist();
    } catch (e) {
      state = state.copyWith(syncStatus: 'error', syncError: _msg(e));
      rethrow;
    }
  }

  /// Fire-and-forget merge after a local data change, when sync is active.
  /// Adopts the merged result so remote changes flow back in too.
  void _syncAfterChange() {
    if (_suppressPush) return;
    if (state.user == null || !state.syncEnabled) return;
    state = state.copyWith(syncStatus: 'syncing', clearError: true);
    final ctl = ref.read(appControllerProvider.notifier);
    backend
        .sync(ctl.appState)
        .then((merged) {
          _suppressPush = true;
          try {
            ctl.replaceState(merged);
          } finally {
            _suppressPush = false;
          }
          state = state.copyWith(syncStatus: 'ok', lastSyncedAt: todayISO());
          _persist();
        })
        .catchError((e) {
          state = state.copyWith(syncStatus: 'error', syncError: _msg(e));
        });
  }

  static String _msg(Object e) =>
      e is Exception ? e.toString().replaceFirst('Exception: ', '') : '$e';
}

final sessionProvider = StateNotifierProvider<SessionController, SessionState>((
  ref,
) {
  return SessionController(
    ref.watch(syncBackendProvider),
    ref.watch(storageProvider).prefs,
    ref,
  );
});
