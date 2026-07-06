import { create } from "zustand";
import { getSyncBackend, type CloudUser } from "./sync";
import { RT } from "./rt";
import { useStore, registerLocalChangeHook } from "./store";

/* Device-level session: onboarding + cloud auth + sync preferences.

   Deliberately kept OUT of AppState so it never lands in an exported backup
   (no leaking your email) and so "already onboarded" is per-device, not
   per-dataset. Persisted under its own key. */

const KEY = "networth.session.v1";

type SyncStatus = "idle" | "syncing" | "ok" | "error";

interface Persisted {
  onboarded: boolean;
  syncEnabled: boolean;
  lastSyncedAt: string | null;
}

function readPersisted(): Persisted {
  const fallback: Persisted = { onboarded: false, syncEnabled: false, lastSyncedAt: null };
  try {
    const raw = localStorage.getItem(KEY);
    if (!raw) return fallback;
    return { ...fallback, ...JSON.parse(raw) };
  } catch {
    return fallback;
  }
}

interface SessionStore {
  hydrated: boolean;
  onboarded: boolean;
  user: CloudUser | null;
  syncEnabled: boolean;
  syncStatus: SyncStatus;
  syncError: string | null;
  lastSyncedAt: string | null;
  backendLabel: string;
  backendIsMock: boolean;

  hydrate: () => Promise<void>;
  completeOnboarding: () => void;
  resetOnboarding: () => void;
  signIn: (email: string, password: string) => Promise<void>;
  signInWithProvider: (provider: "google" | "apple") => Promise<void>;
  signOut: () => Promise<void>;
  setSyncEnabled: (v: boolean) => Promise<void>;
  syncNow: () => Promise<void>;
}

export const useSession = create<SessionStore>((set, get) => {
  const backend = getSyncBackend();

  const persist = () => {
    const { onboarded, syncEnabled, lastSyncedAt } = get();
    try {
      localStorage.setItem(KEY, JSON.stringify({ onboarded, syncEnabled, lastSyncedAt }));
    } catch {}
  };

  return {
    hydrated: false,
    onboarded: false,
    user: null,
    syncEnabled: false,
    syncStatus: "idle",
    syncError: null,
    lastSyncedAt: null,
    backendLabel: backend.label,
    backendIsMock: backend.isMock,

    async hydrate() {
      const p = readPersisted();
      set({ onboarded: p.onboarded, syncEnabled: p.syncEnabled, lastSyncedAt: p.lastSyncedAt });
      let user: CloudUser | null = null;
      try {
        user = await backend.restore();
      } catch {
        user = null;
      }
      set({ user, hydrated: true });
      // On load, if sync is on and we have an account, pull any newer cloud copy.
      if (user && p.syncEnabled) {
        try {
          await get().syncNow();
        } catch {}
      }
    },

    completeOnboarding() {
      set({ onboarded: true });
      persist();
    },
    resetOnboarding() {
      set({ onboarded: false });
      persist();
    },

    async signIn(email, password) {
      const user = await backend.signInWithPassword(email, password);
      set({ user });
    },
    async signInWithProvider(provider) {
      const user = await backend.signInWithProvider(provider);
      set({ user });
    },
    async signOut() {
      await backend.signOut();
      set({ user: null, syncEnabled: false, syncStatus: "idle", syncError: null });
      persist();
    },

    async setSyncEnabled(v) {
      if (v && !get().user) throw new Error("Sign in first to turn on sync.");
      set({ syncEnabled: v });
      persist();
      if (v) await get().syncNow();
      else set({ syncStatus: "idle" });
    },

    /** Reconcile with the cloud via a per-record merge and adopt the result.
        The backend does the read-merge-write atomically, so no device's edits
        are lost and deletions propagate (see lib/merge.ts). */
    async syncNow() {
      const { user, syncEnabled } = get();
      if (!user) throw new Error("Not signed in.");
      if (!syncEnabled) return;
      set({ syncStatus: "syncing", syncError: null });
      try {
        const merged = await backend.sync(RT.state);
        suppressPush = true;
        try {
          useStore.getState().replace(merged);
        } finally {
          suppressPush = false;
        }
        set({ syncStatus: "ok", lastSyncedAt: new Date().toISOString() });
        persist();
      } catch (e) {
        set({ syncStatus: "error", syncError: e instanceof Error ? e.message : "Sync failed." });
        throw e;
      }
    },
  };
});

/* Set while we're writing a freshly-pulled cloud copy into the local store,
   so the change hook doesn't immediately push it straight back up. */
let suppressPush = false;

/** Fire-and-forget merge after a local data change, when sync is active.
    Registered with the data store below. No-op unless signed in + enabled.
    Adopts the merged result so remote changes flow back in too. */
function syncAfterChange() {
  if (suppressPush) return;
  const s = useSession.getState();
  if (!s.hydrated || !s.user || !s.syncEnabled) return;
  useSession.setState({ syncStatus: "syncing", syncError: null });
  getSyncBackend()
    .sync(RT.state)
    .then((merged) => {
      suppressPush = true;
      try {
        useStore.getState().replace(merged);
      } finally {
        suppressPush = false;
      }
      useSession.setState({ syncStatus: "ok", lastSyncedAt: new Date().toISOString() });
    })
    .catch((e) => useSession.setState({ syncStatus: "error", syncError: e instanceof Error ? e.message : "Sync failed." }));
}

registerLocalChangeHook(syncAfterChange);
