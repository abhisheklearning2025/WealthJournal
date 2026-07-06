import type { AppState } from "@/types";
import { isValidState } from "./migrate";
import { mergeStates } from "./merge";

/* ────────────────────────────────────────────────────────────────────────
   Cloud sync backend abstraction.

   The app is LOCAL-FIRST: nothing here runs until the user explicitly signs
   in and turns sync on. Everything works fully offline without ever touching
   this module.

   `SyncBackend.sync(local)` is the seam: it atomically reconciles the local
   state with whatever is in the cloud and returns the merged result (which the
   caller then adopts locally). Merging happens per-record (see lib/merge.ts),
   so two devices editing different things no longer clobber each other.

   Two implementations ship:
   - `MockSyncBackend` — the default; round-trips through a separate
     localStorage namespace. Proves the whole flow with zero infrastructure.
   - `FirestoreSyncBackend` — the real backend; used automatically once the
     NEXT_PUBLIC_FIREBASE_* env vars are set (see SYNC_SETUP.md). The Firebase
     SDK is imported dynamically so it never bundles unless configured.
   ──────────────────────────────────────────────────────────────────────── */

export interface CloudUser {
  email: string;
  name: string;
  provider: "password" | "google" | "apple" | "demo";
}

export interface SyncBackend {
  /** Human label shown in the UI ("Demo cloud", "Firebase", …). */
  readonly label: string;
  /** True for the built-in mock so the UI can show a "not a real server" note. */
  readonly isMock: boolean;
  /** Re-establish a signed-in session on app load, if one persists. */
  restore(): Promise<CloudUser | null>;
  signInWithPassword(email: string, password: string): Promise<CloudUser>;
  signInWithProvider(provider: "google" | "apple"): Promise<CloudUser>;
  signOut(): Promise<void>;
  /** Reconcile local state with the cloud copy and return the merged result. */
  sync(local: AppState): Promise<AppState>;
}

const delay = (ms: number) => new Promise((r) => setTimeout(r, ms));

/** Firestore rejects `undefined`; JSON round-trip drops those keys cleanly. */
function jsonSafe(state: AppState): AppState {
  return JSON.parse(JSON.stringify(state));
}

/* ── Mock backend ─────────────────────────────────────────────────────────
   Persists a "cloud" copy per account in its own localStorage keys, isolated
   from the real local store, and merges on every sync. */
class MockSyncBackend implements SyncBackend {
  readonly label = "Demo cloud";
  readonly isMock = true;
  private SESSION_KEY = "networth.cloud.session";
  private dataKey(email: string) {
    return "networth.cloud.data." + email.toLowerCase();
  }
  private read<T>(key: string): T | null {
    try {
      const raw = localStorage.getItem(key);
      return raw ? (JSON.parse(raw) as T) : null;
    } catch {
      return null;
    }
  }
  private user: CloudUser | null = null;

  async restore(): Promise<CloudUser | null> {
    this.user = this.read<CloudUser>(this.SESSION_KEY);
    return this.user;
  }
  private persistSession() {
    try {
      if (this.user) localStorage.setItem(this.SESSION_KEY, JSON.stringify(this.user));
      else localStorage.removeItem(this.SESSION_KEY);
    } catch {}
  }
  async signInWithPassword(email: string, password: string): Promise<CloudUser> {
    await delay(500);
    const e = email.trim().toLowerCase();
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(e)) throw new Error("Enter a valid email address.");
    if (!password || password.length < 6) throw new Error("Password must be at least 6 characters.");
    this.user = { email: e, name: e.split("@")[0], provider: "password" };
    this.persistSession();
    return this.user;
  }
  async signInWithProvider(provider: "google" | "apple"): Promise<CloudUser> {
    await delay(500);
    const email = provider === "google" ? "you@gmail.com" : "you@icloud.com";
    this.user = { email, name: "You", provider };
    this.persistSession();
    return this.user;
  }
  async signOut(): Promise<void> {
    await delay(150);
    this.user = null;
    this.persistSession();
  }
  async sync(local: AppState): Promise<AppState> {
    await delay(500);
    if (!this.user) throw new Error("Not signed in.");
    const key = this.dataKey(this.user.email);
    const blob = this.read<{ state: AppState }>(key);
    const remote = blob && isValidState(blob.state) ? blob.state : null;
    const merged = mergeStates(local, remote);
    try {
      localStorage.setItem(key, JSON.stringify({ state: merged, at: new Date().toISOString() }));
    } catch {
      throw new Error("Couldn't upload — device storage may be full.");
    }
    return merged;
  }
}

/* ── Firebase / Firestore backend ──────────────────────────────────────────
   Real auth (email + Google/Apple) and one Firestore document per user
   ("sync/{uid}") holding the merged AppState. The read-merge-write runs inside
   a Firestore transaction, so concurrent devices can't clobber each other even
   at the transport layer. Note: a Firestore document is capped at 1 MB — ample
   for personal-finance data, but shard to per-record documents if you ever
   approach it. */

type FbUser = {
  uid: string;
  email: string | null;
  displayName: string | null;
  providerData?: Array<{ providerId?: string }>;
};

function firebaseConfig() {
  return {
    apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY,
    authDomain: process.env.NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN,
    projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID,
    storageBucket: process.env.NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET,
    messagingSenderId: process.env.NEXT_PUBLIC_FIREBASE_MESSAGING_SENDER_ID,
    appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID,
  };
}

export function firebaseConfigured(): boolean {
  return !!(
    process.env.NEXT_PUBLIC_FIREBASE_API_KEY &&
    process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID &&
    process.env.NEXT_PUBLIC_FIREBASE_APP_ID
  );
}

function providerOf(u: FbUser): CloudUser["provider"] {
  const id = u.providerData?.[0]?.providerId || "password";
  if (id.includes("google")) return "google";
  if (id.includes("apple")) return "apple";
  return "password";
}
function mapUser(u: FbUser): CloudUser {
  return {
    email: u.email || "",
    name: u.displayName || (u.email ? u.email.split("@")[0] : "You"),
    provider: providerOf(u),
  };
}
function friendlyAuthError(e: unknown): string {
  const code = (e as { code?: string })?.code || "";
  if (code.includes("invalid-email")) return "Enter a valid email address.";
  if (code.includes("weak-password")) return "Password must be at least 6 characters.";
  if (code.includes("wrong-password") || code.includes("invalid-credential")) return "Incorrect email or password.";
  if (code.includes("email-already-in-use")) return "That email is already registered — check your password.";
  if (code.includes("popup-closed") || code.includes("cancelled")) return "Sign-in was cancelled.";
  if (code.includes("network")) return "Network error — check your connection and try again.";
  return e instanceof Error ? e.message : "Sign-in failed.";
}

class FirestoreSyncBackend implements SyncBackend {
  readonly label = "Firebase";
  readonly isMock = false;

  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  private ctx: Promise<any> | null = null;
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  private fb(): Promise<any> {
    if (this.ctx) return this.ctx;
    this.ctx = (async () => {
      // `firebase` is an OPTIONAL dependency. Install it (`npm i firebase`) and
      // set the NEXT_PUBLIC_FIREBASE_* env vars to activate this backend. Loaded
      // through a string specifier so the app compiles and bundles without the
      // package present — the mock backend is used until it's configured.
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      const load = (m: string): Promise<any> =>
        import(/* webpackIgnore: true */ /* turbopackIgnore: true */ m);
      const [appMod, authMod, fsMod] = await Promise.all([
        load("firebase/app"),
        load("firebase/auth"),
        load("firebase/firestore"),
      ]);
      const app = appMod.getApps().length
        ? appMod.getApps()[0]
        : appMod.initializeApp(firebaseConfig());
      const auth = authMod.getAuth(app);
      await authMod.setPersistence(auth, authMod.browserLocalPersistence).catch(() => {});
      const db = fsMod.getFirestore(app);
      return { auth, db, authMod, fsMod };
    })();
    return this.ctx;
  }

  async restore(): Promise<CloudUser | null> {
    const { auth, authMod } = await this.fb();
    const u: FbUser | null = await new Promise((resolve) => {
      const unsub = authMod.onAuthStateChanged(auth, (usr: FbUser | null) => {
        unsub();
        resolve(usr);
      });
    });
    return u ? mapUser(u) : null;
  }

  async signInWithPassword(email: string, password: string): Promise<CloudUser> {
    const { auth, authMod } = await this.fb();
    const e = email.trim();
    try {
      const cred = await authMod.signInWithEmailAndPassword(auth, e, password);
      return mapUser(cred.user);
    } catch (err) {
      const code = (err as { code?: string })?.code || "";
      // First-time users have no account yet — register them transparently.
      if (code.includes("user-not-found") || code.includes("invalid-credential")) {
        try {
          const cred = await authMod.createUserWithEmailAndPassword(auth, e, password);
          return mapUser(cred.user);
        } catch (err2) {
          throw new Error(friendlyAuthError(err2));
        }
      }
      throw new Error(friendlyAuthError(err));
    }
  }

  async signInWithProvider(provider: "google" | "apple"): Promise<CloudUser> {
    const { auth, authMod } = await this.fb();
    const p =
      provider === "google"
        ? new authMod.GoogleAuthProvider()
        : new authMod.OAuthProvider("apple.com");
    try {
      const cred = await authMod.signInWithPopup(auth, p);
      return mapUser(cred.user);
    } catch (err) {
      throw new Error(friendlyAuthError(err));
    }
  }

  async signOut(): Promise<void> {
    const { auth, authMod } = await this.fb();
    await authMod.signOut(auth);
  }

  async sync(local: AppState): Promise<AppState> {
    const { auth, db, fsMod } = await this.fb();
    const uid = auth.currentUser?.uid;
    if (!uid) throw new Error("Not signed in.");
    const ref = fsMod.doc(db, "sync", uid);
    let merged: AppState = local;
    await fsMod.runTransaction(db, async (tx: { get: (r: unknown) => Promise<{ exists: () => boolean; data: () => { state?: AppState } }>; set: (r: unknown, d: unknown) => void }) => {
      const snap = await tx.get(ref);
      const remoteRaw = snap.exists() ? snap.data().state : null;
      const remote = remoteRaw && isValidState(remoteRaw) ? remoteRaw : null;
      merged = mergeStates(local, remote);
      tx.set(ref, { state: jsonSafe(merged), updatedAt: fsMod.serverTimestamp() });
    });
    return merged;
  }
}

let _backend: SyncBackend | null = null;
export function getSyncBackend(): SyncBackend {
  if (_backend) return _backend;
  _backend = firebaseConfigured() ? new FirestoreSyncBackend() : new MockSyncBackend();
  return _backend;
}
