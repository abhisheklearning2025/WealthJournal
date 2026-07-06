# Cloud sync setup (Firebase / Firestore)

WealthJournal is **local-first**: everything works offline with no account. Cloud
sync is optional. Until you configure Firebase, both apps run on a built-in
**mock backend** that round-trips through local storage — the whole sign-in → sync
flow works for demos, but nothing leaves the device.

This guide turns on **real** cross-device sync. The sync itself is **per-record**:
each account / transaction / loan / snapshot carries an `updatedAt` timestamp and
deletions are tracked as tombstones, so two devices editing different things merge
cleanly instead of overwriting each other (see `web/lib/merge.ts` /
`mobile/lib/services/merge.dart`, both covered by tests).

> **You must create the Firebase project yourself** — it needs a Google account
> and credentials, which the app can't (and shouldn't) create for you. The steps
> below are ~15 minutes.

---

## 1. Create the Firebase project (once)

1. Go to the [Firebase console](https://console.firebase.google.com/) → **Add project**.
2. **Build → Authentication → Get started.** Enable the sign-in methods you want:
   - **Email/Password** (required for the email form)
   - **Google** and/or **Apple** (optional; Apple needs an Apple Developer account)
3. **Build → Firestore Database → Create database** (Production mode, pick a region).
4. Set security rules so each user can only touch their own document
   (**Firestore → Rules**):

   ```
   rules_version = '2';
   service cloud.firestore {
     match /databases/{database}/documents {
       match /sync/{uid} {
         allow read, write: if request.auth != null && request.auth.uid == uid;
       }
     }
   }
   ```

Data layout: one document per user at `sync/{uid}` holding `{ state, updatedAt }`,
where `state` is the whole merged `AppState`. (A Firestore document is capped at
1 MB — plenty for personal-finance data; shard to per-record documents later if
you ever approach it.)

---

## 2. Web (Next.js)

1. In the Firebase console: **Project settings → General → Your apps → Web app**
   (`</>`), register an app, and copy the config values.
2. Install the SDK (it's an optional dependency, not bundled by default):

   ```bash
   cd web
   npm i firebase
   ```

3. Copy `web/.env.local.example` to `web/.env.local` and fill in the six
   `NEXT_PUBLIC_FIREBASE_*` values.
4. Restart `npm run dev`.

That's it. `getSyncBackend()` (in `web/lib/sync.ts`) automatically uses
`FirestoreSyncBackend` when those env vars are present, and the mock otherwise —
no code change. For Google/Apple sign-in, add your dev + prod domains under
**Authentication → Settings → Authorized domains**.

---

## 3. Mobile (Flutter)

Mobile can't lazy-load packages the way the web does, so the Firebase backend
ships as a ready-to-paste sketch in `mobile/lib/services/sync.dart` rather than
compiled code (keeping the default build dependency-free).

1. Add the packages and generate config:

   ```bash
   cd mobile
   flutter pub add firebase_core firebase_auth cloud_firestore
   dart pub global activate flutterfire_cli   # if not already
   flutterfire configure                       # writes lib/firebase_options.dart
   ```

2. In `mobile/lib/services/sync.dart`, **uncomment** the `FirestoreSyncBackend`
   class at the bottom and add the two imports shown there.
3. In `mobile/lib/main.dart`, initialize Firebase and choose the backend:

   ```dart
   import 'package:firebase_core/firebase_core.dart';
   import 'firebase_options.dart';
   // ...
   await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
   // then in the ProviderScope overrides, replace the mock line with:
   syncBackendProvider.overrideWithValue(FirestoreSyncBackend()),
   ```

   (Keep `MockSyncBackend` as a fallback if you want a build that runs without
   Firebase configured.)

4. iOS/Android need the usual FlutterFire native setup (`google-services.json` /
   `GoogleService-Info.plist`) — `flutterfire configure` handles most of it.

---

## 4. Verify

- **Web:** `cd web && npm test` runs the merge-engine tests (`node --test`).
- **Mobile:** `cd mobile && flutter test` runs `test/merge_test.dart`.
- End-to-end: sign in on two devices/browsers, edit different records on each,
  and confirm both sets survive after a sync; delete on one and confirm it stays
  deleted on the other.

## Notes / future work

- **Merge granularity:** loans merge as a whole record (including their
  repayments), so a repayment added on one device while the same loan is edited
  on another resolves last-write-wins at the loan level. Fine for typical use;
  split repayments into their own records if you need finer merging.
- **"Clear all data" with sync on** is intentionally a *local* action (it doesn't
  push). The cloud copy remains until the next sync merges it back; if you want
  "clear everywhere", sign out (or disable sync) first.
- **Tombstones** currently accumulate. If a very long-lived account generates
  many deletes, add periodic pruning of tombstones older than, say, 90 days.
