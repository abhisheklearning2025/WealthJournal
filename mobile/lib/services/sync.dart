import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import 'merge.dart';

/* ────────────────────────────────────────────────────────────────────────
   Cloud sync backend abstraction (mirror of web/lib/sync.ts).

   The app is LOCAL-FIRST: nothing here runs until the user explicitly signs
   in and turns sync on. Everything works fully offline without ever touching
   this module.

   [SyncBackend] is the seam. The shipped default is [MockSyncBackend], which
   simulates a remote by round-tripping data through separate SharedPreferences
   keys ("networth.cloud.*"). It proves the whole flow end-to-end with zero
   infrastructure.

   To go live, implement [SyncBackend] against a real provider (Supabase /
   Firebase) and return it from the sync backend provider. Nothing else
   changes — the session controller and Settings UI talk to the interface,
   never the implementation.
   ──────────────────────────────────────────────────────────────────────── */

class CloudUser {
  final String email;
  final String name;
  final String provider; // password | google | apple | demo
  const CloudUser({
    required this.email,
    required this.name,
    required this.provider,
  });
  Map<String, dynamic> toJson() => {
    'email': email,
    'name': name,
    'provider': provider,
  };
  factory CloudUser.fromJson(Map j) => CloudUser(
    email: (j['email'] ?? '') as String,
    name: (j['name'] ?? '') as String,
    provider: (j['provider'] ?? 'password') as String,
  );
}

abstract class SyncBackend {
  /// Human label shown in the UI ("Demo cloud", "Supabase", …).
  String get label;

  /// True for the built-in mock so the UI can show a "not a real server" note.
  bool get isMock;

  /// Re-establish a signed-in session on app load, if one persists.
  CloudUser? restore();

  Future<CloudUser> signInWithPassword(String email, String password);
  Future<CloudUser> signInWithProvider(String provider);
  Future<void> signOut();

  /// Reconcile local state with the cloud copy and return the merged result.
  /// Merging is per-record (see services/merge.dart), so two devices editing
  /// different things no longer clobber each other.
  Future<AppState> sync(AppState local);
}

/// A believable stand-in: persists a "cloud" copy of the data per account in
/// its own SharedPreferences keys, isolated from the real local store. Swap
/// for a network backend without touching any caller.
class MockSyncBackend implements SyncBackend {
  final SharedPreferences prefs;
  MockSyncBackend(this.prefs);

  static const _sessionKey = 'networth.cloud.session';
  String _dataKey(String email) => 'networth.cloud.data.${email.toLowerCase()}';

  CloudUser? _user;

  @override
  String get label => 'Demo cloud';
  @override
  bool get isMock => true;

  @override
  CloudUser? restore() {
    final raw = prefs.getString(_sessionKey);
    if (raw == null) return null;
    try {
      _user = CloudUser.fromJson(jsonDecode(raw) as Map);
    } catch (_) {
      _user = null;
    }
    return _user;
  }

  Future<void> _persistSession() async {
    if (_user != null) {
      await prefs.setString(_sessionKey, jsonEncode(_user!.toJson()));
    } else {
      await prefs.remove(_sessionKey);
    }
  }

  @override
  Future<CloudUser> signInWithPassword(String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 500));
    final e = email.trim().toLowerCase();
    final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e);
    if (!valid) throw Exception('Enter a valid email address.');
    if (password.length < 6) {
      throw Exception('Password must be at least 6 characters.');
    }
    _user = CloudUser(email: e, name: e.split('@').first, provider: 'password');
    await _persistSession();
    return _user!;
  }

  @override
  Future<CloudUser> signInWithProvider(String provider) async {
    await Future.delayed(const Duration(milliseconds: 500));
    final email = provider == 'google' ? 'you@gmail.com' : 'you@icloud.com';
    _user = CloudUser(email: email, name: 'You', provider: provider);
    await _persistSession();
    return _user!;
  }

  @override
  Future<void> signOut() async {
    await Future.delayed(const Duration(milliseconds: 150));
    _user = null;
    await _persistSession();
  }

  @override
  Future<AppState> sync(AppState local) async {
    await Future.delayed(const Duration(milliseconds: 500));
    final u = _user;
    if (u == null) throw Exception('Not signed in.');
    AppState? remote;
    final raw = prefs.getString(_dataKey(u.email));
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw) as Map;
        remote = AppState.fromJson(decoded['state'] as Map);
      } catch (_) {
        remote = null;
      }
    }
    final merged = mergeStates(local, remote);
    await prefs.setString(
      _dataKey(u.email),
      jsonEncode({'state': merged.toJson(), 'at': todayISO()}),
    );
    return merged;
  }
}

/* ── Firebase / Firestore backend (drop-in — see SYNC_SETUP.md) ─────────────
   Mobile can't lazy-load packages the way the web does, so this backend lives
   here as a ready-to-paste sketch rather than compiled code — that keeps the
   default build free of the Firebase dependency. To go live:

   1. `flutter pub add firebase_core firebase_auth cloud_firestore`
   2. `flutterfire configure` (generates lib/firebase_options.dart)
   3. In main(): `await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);`
      then override syncBackendProvider with FirestoreSyncBackend() when Firebase
      is available (fall back to MockSyncBackend otherwise).
   4. Paste the class below (uncommented) and add the imports.

   The read-merge-write runs inside a Firestore transaction, so concurrent
   devices can't clobber each other even at the transport layer. A Firestore
   document is capped at 1 MB — ample for personal-finance data.

   // import 'package:firebase_auth/firebase_auth.dart' as fba;
   // import 'package:cloud_firestore/cloud_firestore.dart';
   //
   // class FirestoreSyncBackend implements SyncBackend {
   //   final fba.FirebaseAuth _auth = fba.FirebaseAuth.instance;
   //   final FirebaseFirestore _db = FirebaseFirestore.instance;
   //   @override String get label => 'Firebase';
   //   @override bool get isMock => false;
   //
   //   CloudUser _map(fba.User u) => CloudUser(
   //     email: u.email ?? '',
   //     name: u.displayName ?? (u.email?.split('@').first ?? 'You'),
   //     provider: (u.providerData.isNotEmpty ? u.providerData.first.providerId : 'password')
   //         .contains('google') ? 'google'
   //         : (u.providerData.isNotEmpty && u.providerData.first.providerId.contains('apple'))
   //             ? 'apple' : 'password',
   //   );
   //
   //   @override CloudUser? restore() {
   //     final u = _auth.currentUser; return u == null ? null : _map(u);
   //   }
   //   @override Future<CloudUser> signInWithPassword(String e, String p) async {
   //     try {
   //       final c = await _auth.signInWithEmailAndPassword(email: e.trim(), password: p);
   //       return _map(c.user!);
   //     } on fba.FirebaseAuthException catch (err) {
   //       if (err.code == 'user-not-found' || err.code == 'invalid-credential') {
   //         final c = await _auth.createUserWithEmailAndPassword(email: e.trim(), password: p);
   //         return _map(c.user!);
   //       }
   //       throw Exception(_friendly(err.code));
   //     }
   //   }
   //   @override Future<CloudUser> signInWithProvider(String provider) async {
   //     final p = provider == 'google'
   //         ? fba.GoogleAuthProvider() : fba.AppleAuthProvider();
   //     final c = await _auth.signInWithProvider(p);   // web/desktop; use google_sign_in on mobile
   //     return _map(c.user!);
   //   }
   //   @override Future<void> signOut() => _auth.signOut();
   //
   //   @override Future<AppState> sync(AppState local) async {
   //     final uid = _auth.currentUser?.uid;
   //     if (uid == null) throw Exception('Not signed in.');
   //     final ref = _db.collection('sync').doc(uid);
   //     late AppState merged;
   //     await _db.runTransaction((tx) async {
   //       final snap = await tx.get(ref);
   //       final remote = snap.exists ? AppState.fromJson(snap.data()!['state'] as Map) : null;
   //       merged = mergeStates(local, remote);
   //       tx.set(ref, {'state': merged.toJson(), 'updatedAt': FieldValue.serverTimestamp()});
   //     });
   //     return merged;
   //   }
   // }
   ──────────────────────────────────────────────────────────────────────── */
