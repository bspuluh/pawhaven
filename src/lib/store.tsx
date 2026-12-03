"use client";

/**
 * App data layer. Two backends behind one API:
 *
 *  - **Supabase** (when NEXT_PUBLIC_SUPABASE_URL + NEXT_PUBLIC_SUPABASE_ANON_KEY are set):
 *    data is loaded from Postgres (RLS-filtered) into the same `DB` shape, every mutation updates the
 *    UI immediately and is then written to Supabase in order. If a write is rejected the store reloads
 *    from the server and exposes `syncError`. Auth, email verification and password reset use Supabase Auth.
 *  - **Demo** (no env vars): the original localStorage mock, seeded with demo data.
 *
 * Pages only talk to `useStore()`, never to Supabase or localStorage directly.
 */

import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from "react";
import { createSeed } from "./seed";
import { supabase } from "./supabase";
import { fetchAll, petToRow, uploadPhotos } from "./remote";
import type {
  Application,
  ApplicationStatus,
  Conversation,
  DB,
  Pet,
  PetDraft,
  PetStatus,
  Report,
  ReportReason,
  User,
} from "./types";

const STORAGE_KEY = "pawhaven-db-v1";
/** In Supabase mode only device-local state (drafts, pending verification email) lives in localStorage. */
const LOCAL_KEY = "pawhaven-local-v1";

const sb = supabase;
export const BACKEND: "supabase" | "demo" = sb ? "supabase" : "demo";

export const uid = (prefix: string) => `${prefix}_${Math.random().toString(36).slice(2, 10)}${Date.now().toString(36).slice(-4)}`;
/** Supabase tables use uuid primary keys; the demo store keeps its readable prefixed ids. */
const newId = (prefix: string) => (sb ? crypto.randomUUID() : uid(prefix));
const nowIso = () => new Date().toISOString();

export const emptyDraft = (): PetDraft => ({
  name: "",
  species: "",
  breed: "",
  ageMonths: "",
  sex: "",
  size: "",
  color: "",
  city: "",
  listingType: "rehoming",
  fee: "",
  health: { vaccinated: false, spayedNeutered: false, microchipped: false, dewormed: false, specialNeeds: false, notes: "" },
  temperament: [],
  goodWith: [],
  story: "",
  reasonForRehoming: "",
  photos: [],
});

const emptyDb = (): DB => ({
  version: 1,
  users: [],
  pets: [],
  applications: [],
  conversations: [],
  reports: [],
  tickets: [],
  saved: {},
  sessionUserId: null,
  pendingVerificationEmail: null,
  resetTokens: {},
  draft: null,
  applicationDrafts: {},
  blocks: {},
});

type Result<T = void> = { ok: true; data: T } | { ok: false; error: string };
const ok = <T,>(data: T): Result<T> => ({ ok: true, data });
const fail = (error: string): Result<never> => ({ ok: false, error });

export interface StoreValue {
  db: DB;
  /** false until data has been loaded (localStorage or Supabase). Render skeletons/loading until true. */
  ready: boolean;
  currentUser: User | null;
  backend: "supabase" | "demo";
  /** Last failed background write (Supabase mode). Shown as a toast by <SyncErrorToaster />. */
  syncError: string | null;
  clearSyncError(): void;

  // auth
  login(email: string, password: string): Promise<Result<User>>;
  signup(input: { name: string; email: string; password: string; city: string; accountType: "private" | "shelter" }): Promise<Result<User>>;
  logout(): void;
  verifyEmail(code: string): Promise<Result>;
  resendVerification(): Promise<Result>;
  /** Demo: returns a token for the on-screen reset link. Supabase: emails the link and returns null. */
  requestPasswordReset(email: string): Promise<Result<string | null>>;
  /** Whether /reset-password can show the form (valid demo token, or a Supabase recovery session). */
  canResetPassword(token: string): boolean;
  resetPassword(token: string, password: string): Promise<Result>;

  // account
  /** `emailChangePending` is true when Supabase sent a confirmation link to a new address. */
  updateProfile(patch: Partial<Pick<User, "name" | "email" | "city" | "phone" | "bio" | "preferences">>): Promise<Result<{ emailChangePending: boolean }>>;
  changePassword(current: string, next: string): Promise<Result>;
  deleteAccount(): Promise<void>;

  // pets
  getPet(id: string): Pet | undefined;
  publicPets(): Pet[]; // active only
  myPets(): Pet[];
  isSaved(petId: string): boolean;
  toggleSave(petId: string): boolean; // returns new saved state; false + no-op if logged out
  savedPets(): Pet[];
  incrementViews(petId: string): void;

  // post-a-pet wizard
  saveDraft(patch: Partial<PetDraft>): void;
  startEditing(petId: string): void;
  clearDraft(): void;
  submitDraft(): Promise<Result<Pet>>;
  setPetStatus(petId: string, status: PetStatus, note?: string): void;
  deletePet(petId: string): void;

  // applications
  submitApplication(petId: string, answers: Application["answers"]): Result<Application>;
  myApplications(): Application[];
  applicationsForPet(petId: string): Application[];
  incomingApplications(): Application[]; // across all my listings
  setApplicationStatus(appId: string, status: ApplicationStatus): void;
  /** Application drafts ("Save draft" on the apply form). Pass null to clear. Kept on this device. */
  getApplicationDraft(petId: string): Application["answers"] | undefined;
  saveApplicationDraft(petId: string, answers: Application["answers"] | null): Result;

  // messages
  myConversations(): Conversation[];
  startConversation(petId: string): Result<Conversation>;
  /** Owner-side: open (or create) the conversation about `petId` with another user, e.g. an applicant. */
  startConversationWith(petId: string, otherUserId: string): Result<Conversation>;
  sendMessage(conversationId: string, text: string): Result;
  markRead(conversationId: string): void;
  unreadCount(): number;
  getUser(id: string): User | undefined;
  /** Hide every conversation with `userId` for the current user and stop new ones from being started. */
  blockUser(userId: string): Result;
  isBlocked(userId: string): boolean;
  /** Demo only: the other participant answers with a canned reply. No-op with Supabase (real people reply). */
  simulateReply(conversationId: string): void;

  // trust & safety
  report(input: { targetType: Report["targetType"]; targetId: string; reason: ReportReason; details: string }): Result;
  setReportStatus(reportId: string, status: Report["status"]): void;
  submitTicket(topic: string, message: string): void;

  // dev
  resetDemoData(): void;
}

const StoreContext = createContext<StoreValue | null>(null);

function loadDemo(): DB {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw) as DB;
      if (parsed && parsed.version === 1) return parsed;
    }
  } catch {
    /* ignore */
  }
  return createSeed();
}

type LocalSlice = Pick<DB, "draft" | "applicationDrafts" | "pendingVerificationEmail">;
function loadLocal(): Partial<LocalSlice> {
  try {
    return JSON.parse(localStorage.getItem(LOCAL_KEY) ?? "{}") as Partial<LocalSlice>;
  } catch {
    return {};
  }
}

/** Human-friendly versions of the Supabase Auth errors users actually hit. */
function authError(message: string): string {
  if (/invalid login credentials/i.test(message)) return "That email and password don't match our records.";
  if (/email not confirmed/i.test(message)) return "Please verify your email before logging in.";
  if (/already registered|already been registered/i.test(message)) return "An account with this email already exists.";
  if (/token has expired|otp.*(expired|invalid)|invalid.*otp/i.test(message)) return "That code is invalid or has expired. Request a new one.";
  if (/rate limit|too many/i.test(message)) return "Too many attempts. Please wait a minute and try again.";
  if (/same.*password|different from the old/i.test(message)) return "Choose a password you haven’t used here.";
  return message;
}

export function StoreProvider({ children }: { children: React.ReactNode }) {
  const [db, setDb] = useState<DB>(() => (sb ? emptyDb() : createSeed()));
  const [ready, setReady] = useState(false);
  const [syncError, setSyncError] = useState<string | null>(null);
  const [recovery, setRecovery] = useState(false);
  const dbRef = useRef(db);
  dbRef.current = db;
  /** Serialises Supabase writes so e.g. "create conversation" lands before "send first message". */
  const queue = useRef<Promise<void>>(Promise.resolve());
  const refreshSeq = useRef(0);
  const appliedSeq = useRef(0);

  /** Synchronous update: mutates a clone, persists locally, and re-renders. */
  const update = useCallback((fn: (d: DB) => void) => {
    const next = structuredClone(dbRef.current);
    fn(next);
    dbRef.current = next;
    try {
      if (sb) {
        const local: LocalSlice = { draft: next.draft, applicationDrafts: next.applicationDrafts, pendingVerificationEmail: next.pendingVerificationEmail };
        localStorage.setItem(LOCAL_KEY, JSON.stringify(local));
      } else {
        localStorage.setItem(STORAGE_KEY, JSON.stringify(next));
      }
    } catch {
      /* quota (large photos) — state still updates in memory */
    }
    setDb(next);
  }, []);

  /** Reload everything the current session may see from Supabase (waits for queued writes first). */
  const refresh = useCallback(async (userId?: string | null) => {
    if (!sb) return;
    const seq = ++refreshSeq.current;
    await queue.current;
    const uidNow = userId !== undefined ? userId : (await sb.auth.getSession()).data.session?.user.id ?? null;
    try {
      const remote = await fetchAll(sb, uidNow);
      if (seq < appliedSeq.current) return; // a newer load already landed
      appliedSeq.current = seq;
      update((n) => Object.assign(n, remote));
    } catch (e) {
      console.error("[pawhaven] load failed", e);
      setSyncError("We couldn’t load the latest data. Check your connection and try again.");
    } finally {
      setReady(true);
    }
  }, [update]);

  /** Queue a Supabase write. On failure: log, surface a toast and resync from the server. */
  const sync = useCallback((label: string, op: () => PromiseLike<{ error: { message: string } | null } | void>) => {
    if (!sb) return;
    queue.current = queue.current.then(async () => {
      try {
        const res = await op();
        if (res && res.error) throw new Error(res.error.message);
      } catch (e) {
        console.error(`[pawhaven] ${label} failed`, e);
        setSyncError(`Couldn’t save your change (${label}). Please try again.`);
        void refresh();
      }
    });
  }, [refresh]);

  // ── Boot ──────────────────────────────────────────────────
  useEffect(() => {
    if (!sb) {
      const loaded = loadDemo();
      dbRef.current = loaded;
      setDb(loaded);
      setReady(true);
      const onStorage = (e: StorageEvent) => {
        if (e.key === STORAGE_KEY) {
          const next = loadDemo();
          dbRef.current = next;
          setDb(next);
        }
      };
      window.addEventListener("storage", onStorage);
      return () => window.removeEventListener("storage", onStorage);
    }

    update((n) => Object.assign(n, loadLocal()));
    const { data: sub } = sb.auth.onAuthStateChange((event, session) => {
      if (event === "PASSWORD_RECOVERY") setRecovery(true);
      if (event === "SIGNED_OUT") setRecovery(false);
      if (event === "INITIAL_SESSION" || event === "SIGNED_IN" || event === "SIGNED_OUT" || event === "USER_UPDATED") {
        // Defer: calling Supabase inside this callback can deadlock the auth lock.
        setTimeout(() => void refresh(session?.user.id ?? null), 0);
      }
    });
    const onFocus = () => void refresh();
    window.addEventListener("focus", onFocus);
    return () => {
      sub.subscription.unsubscribe();
      window.removeEventListener("focus", onFocus);
    };
  }, [refresh, update]);

  // ── Realtime: new messages / applications from other people ──
  const sessionUserId = db.sessionUserId;
  useEffect(() => {
    if (!sb || !sessionUserId) return;
    let timer: ReturnType<typeof setTimeout> | undefined;
    const soon = () => {
      clearTimeout(timer);
      timer = setTimeout(() => void refresh(), 400);
    };
    const channel = sb
      .channel(`pawhaven-${sessionUserId}`)
      .on("postgres_changes", { event: "*", schema: "public", table: "messages" }, soon)
      .on("postgres_changes", { event: "*", schema: "public", table: "conversations" }, soon)
      .on("postgres_changes", { event: "*", schema: "public", table: "applications" }, soon)
      .subscribe();
    return () => {
      clearTimeout(timer);
      void sb.removeChannel(channel);
    };
  }, [sessionUserId, refresh]);

  const value = useMemo<StoreValue>(() => {
    const d = db;
    const me = d.users.find((u) => u.id === d.sessionUserId) ?? null;
    const meId = me?.id ?? null;

    const requireUser = (): Result<User> => (me ? ok(me) : fail("Please log in to continue."));
    const myBlocks = meId ? d.blocks?.[meId] ?? [] : [];
    const visibleTo = (c: Conversation, userId: string) =>
      c.participantIds.includes(userId) && !c.participantIds.some((p) => p !== userId && myBlocks.includes(p));
    const blockedNow = (userId: string, otherId: string) => (dbRef.current.blocks?.[userId] ?? []).includes(otherId);

    return {
      db: d,
      ready,
      currentUser: me,
      backend: BACKEND,
      syncError,
      clearSyncError: () => setSyncError(null),

      // ── Auth ────────────────────────────────────────────
      async login(email, password) {
        const e = email.trim().toLowerCase();
        if (sb) {
          const { data, error } = await sb.auth.signInWithPassword({ email: e, password });
          if (error) {
            const msg = authError(error.message);
            if (/verify your email/i.test(msg)) update((n) => { n.pendingVerificationEmail = e; });
            return fail(msg);
          }
          await refresh(data.user.id);
          const u = dbRef.current.users.find((x) => x.id === data.user.id);
          return u ? ok(u) : fail("Your profile couldn’t be loaded. Please try again.");
        }
        const u = dbRef.current.users.find((x) => x.email.toLowerCase() === e);
        if (!u || u.password !== password) return fail("That email and password don't match our records.");
        if (!u.emailVerified) {
          update((n) => { n.pendingVerificationEmail = u.email; });
          return fail("Please verify your email before logging in.");
        }
        update((n) => { n.sessionUserId = u.id; });
        return ok(u);
      },
      async signup({ name, email, password, city, accountType }) {
        const e = email.trim().toLowerCase();
        if (sb) {
          const { data, error } = await sb.auth.signUp({
            email: e,
            password,
            options: {
              data: { name: name.trim(), city: city.trim(), account_type: accountType },
              emailRedirectTo: `${window.location.origin}/pets`,
            },
          });
          if (error) return fail(authError(error.message));
          // With email confirmation on, an existing address comes back as a user with no identities.
          if (!data.user || data.user.identities?.length === 0) return fail("An account with this email already exists.");
          update((n) => { n.pendingVerificationEmail = e; });
          return ok({
            id: data.user.id, name: name.trim(), email: e, password: "", city: city.trim(), role: "user", accountType,
            emailVerified: !!data.user.email_confirmed_at, createdAt: nowIso(),
            preferences: { emailNotifications: true, messageNotifications: true, showCity: true, profileVisible: true },
          });
        }
        if (dbRef.current.users.some((x) => x.email.toLowerCase() === e)) return fail("An account with this email already exists.");
        const u: User = {
          id: uid("u"), name: name.trim(), email: e, password, city: city.trim(), role: "user", accountType,
          emailVerified: false, createdAt: nowIso(),
          preferences: { emailNotifications: true, messageNotifications: true, showCity: true, profileVisible: true },
        };
        update((n) => { n.users.push(u); n.pendingVerificationEmail = e; });
        return ok(u);
      },
      logout() {
        if (sb) {
          update((n) => { n.sessionUserId = null; });
          void sb.auth.signOut();
          return;
        }
        update((n) => { n.sessionUserId = null; });
      },
      async verifyEmail(code) {
        const email = dbRef.current.pendingVerificationEmail;
        if (!email) return fail("There's no email waiting to be verified.");
        if (!/^\d{6}$/.test(code)) return fail("Enter the 6-digit code from your email.");
        if (sb) {
          const { data, error } = await sb.auth.verifyOtp({ email, token: code, type: "email" });
          if (error) return fail(authError(error.message));
          update((n) => { n.pendingVerificationEmail = null; });
          await refresh(data.user?.id ?? null);
          return ok(undefined);
        }
        // Demo: any 6 digits are accepted.
        update((n) => {
          const u = n.users.find((x) => x.email === email);
          if (u) { u.emailVerified = true; n.sessionUserId = u.id; }
          n.pendingVerificationEmail = null;
        });
        return ok(undefined);
      },
      async resendVerification() {
        const email = dbRef.current.pendingVerificationEmail;
        if (!sb || !email) return ok(undefined);
        const { error } = await sb.auth.resend({ type: "signup", email, options: { emailRedirectTo: `${window.location.origin}/pets` } });
        return error ? fail(authError(error.message)) : ok(undefined);
      },
      async requestPasswordReset(email) {
        const e = email.trim().toLowerCase();
        if (sb) {
          const { error } = await sb.auth.resetPasswordForEmail(e, { redirectTo: `${window.location.origin}/reset-password` });
          // Don't reveal whether the account exists; only surface rate limits.
          if (error && /rate limit|too many/i.test(error.message)) return fail(authError(error.message));
          return ok(null);
        }
        const token = uid("rt");
        // Always "succeed" to avoid account enumeration; only store a token if the user exists.
        if (dbRef.current.users.some((x) => x.email.toLowerCase() === e)) {
          update((n) => { n.resetTokens[token] = e; });
        }
        return ok(token);
      },
      canResetPassword: (token) => (sb ? recovery || !!d.sessionUserId : !!token && !!d.resetTokens[token]),
      async resetPassword(token, password) {
        if (sb) {
          const { error } = await sb.auth.updateUser({ password });
          if (error) return fail(authError(error.message));
          setRecovery(false);
          await sb.auth.signOut(); // match the demo flow: log in again with the new password
          return ok(undefined);
        }
        const email = dbRef.current.resetTokens[token];
        if (!email) return fail("This reset link has expired. Please request a new one.");
        update((n) => {
          const u = n.users.find((x) => x.email === email);
          if (u) u.password = password;
          delete n.resetTokens[token];
        });
        return ok(undefined);
      },

      // ── Account ─────────────────────────────────────────
      async updateProfile(patch) {
        const r = requireUser(); if (!r.ok) return r;
        const newEmail = patch.email?.trim().toLowerCase();
        const emailChanged = !!newEmail && newEmail !== r.data.email.toLowerCase();
        if (!sb && emailChanged && dbRef.current.users.some((x) => x.id !== meId && x.email.toLowerCase() === newEmail)) {
          return fail("That email is already in use.");
        }
        if (sb && emailChanged) {
          const { error } = await sb.auth.updateUser({ email: newEmail }, { emailRedirectTo: `${window.location.origin}/account` });
          if (error) return fail(authError(error.message));
        }
        update((n) => {
          const u = n.users.find((x) => x.id === meId)!;
          // With Supabase the email only changes once the new address is confirmed.
          const { email: _email, ...rest } = patch;
          void _email;
          Object.assign(u, sb ? rest : patch, patch.preferences ? { preferences: { ...u.preferences, ...patch.preferences } } : {});
          n.pets.forEach((p) => { if (p.ownerId === meId && patch.name) p.ownerName = patch.name; });
        });
        if (sb) {
          const u = dbRef.current.users.find((x) => x.id === meId)!;
          const pub = await sb.from("profiles").update({ name: u.name, city: u.city, bio: u.bio ?? null }).eq("id", meId!);
          const priv = await sb.from("profile_private").update({ phone: u.phone ?? null, preferences: u.preferences }).eq("id", meId!);
          const error = pub.error ?? priv.error;
          if (error) {
            void refresh();
            return fail("We couldn’t save your profile. Please try again.");
          }
        }
        return ok({ emailChangePending: !!sb && emailChanged });
      },
      async changePassword(current, next) {
        const r = requireUser(); if (!r.ok) return r;
        if (sb) {
          // Supabase doesn't check the old password on update, so confirm it first.
          const check = await sb.auth.signInWithPassword({ email: r.data.email, password: current });
          if (check.error) return fail("Your current password is incorrect.");
          const { error } = await sb.auth.updateUser({ password: next });
          return error ? fail(authError(error.message)) : ok(undefined);
        }
        if (r.data.password !== current) return fail("Your current password is incorrect.");
        update((n) => { n.users.find((x) => x.id === meId)!.password = next; });
        return ok(undefined);
      },
      async deleteAccount() {
        if (!meId) return;
        if (sb) {
          const { error } = await sb.rpc("delete_my_account");
          if (error) {
            setSyncError("We couldn’t delete your account. Please try again or contact support.");
            return;
          }
          update((n) => { Object.assign(n, emptyDb(), { pets: n.pets.filter((p) => p.ownerId !== meId) }); });
          await sb.auth.signOut();
          return;
        }
        update((n) => {
          n.users = n.users.filter((u) => u.id !== meId);
          const myPetIds = new Set(n.pets.filter((p) => p.ownerId === meId).map((p) => p.id));
          n.pets = n.pets.filter((p) => p.ownerId !== meId);
          n.applications = n.applications.filter((a) => a.applicantId !== meId && !myPetIds.has(a.petId));
          Object.keys(n.saved).forEach((k) => { n.saved[k] = n.saved[k].filter((x) => !myPetIds.has(x)); });
          n.conversations = n.conversations.filter((c) => !c.participantIds.includes(meId));
          delete n.saved[meId];
          if (n.blocks) delete n.blocks[meId];
          n.sessionUserId = null;
        });
      },

      // ── Pets ────────────────────────────────────────────
      getPet: (id) => d.pets.find((p) => p.id === id),
      publicPets: () => d.pets.filter((p) => p.status === "active"),
      myPets: () => (meId ? d.pets.filter((p) => p.ownerId === meId) : []),
      isSaved: (petId) => (meId ? (d.saved[meId] ?? []).includes(petId) : false),
      toggleSave(petId) {
        if (!meId) return false;
        let saved = false;
        update((n) => {
          const list = n.saved[meId] ?? [];
          saved = !list.includes(petId);
          n.saved[meId] = saved ? [...list, petId] : list.filter((x) => x !== petId);
        });
        sync("save pet", () =>
          saved
            ? sb!.from("saved_pets").insert({ user_id: meId, pet_id: petId })
            : sb!.from("saved_pets").delete().match({ user_id: meId, pet_id: petId }),
        );
        return saved;
      },
      savedPets: () => (meId ? (d.saved[meId] ?? []).map((id) => d.pets.find((p) => p.id === id)).filter((p): p is Pet => !!p) : []),
      incrementViews(petId) {
        update((n) => { const p = n.pets.find((x) => x.id === petId); if (p) p.views += 1; });
        sync("count view", () => sb!.rpc("increment_pet_views", { pet_id: petId }));
      },

      // ── Post-a-pet wizard (draft stays on this device) ──
      saveDraft(patch) {
        update((n) => { n.draft = { ...(n.draft ?? emptyDraft()), ...patch }; });
      },
      startEditing(petId) {
        const p = dbRef.current.pets.find((x) => x.id === petId);
        if (!p) return;
        update((n) => {
          n.draft = {
            editingId: p.id, name: p.name, species: p.species, breed: p.breed, ageMonths: p.ageMonths, sex: p.sex, size: p.size,
            color: p.color, city: p.city, listingType: p.listingType, fee: p.fee, health: { ...p.health },
            temperament: [...p.temperament], goodWith: [...p.goodWith], story: p.story, reasonForRehoming: p.reasonForRehoming ?? "", photos: [...p.photos],
            ageUnit: p.ageMonths >= 12 && p.ageMonths % 12 === 0 ? "years" : "months",
            details: p.details ? { ...p.details } : undefined,
          };
        });
      },
      clearDraft() {
        update((n) => { n.draft = null; });
      },
      async submitDraft() {
        const r = requireUser(); if (!r.ok) return r;
        const dr = dbRef.current.draft;
        if (!dr) return fail("Nothing to submit yet.");
        if (!dr.name || !dr.species || !dr.breed || dr.ageMonths === "" || !dr.sex || !dr.size || !dr.city) return fail("Please complete the basics step.");
        if (dr.story.trim().length < 40) return fail("Please tell us a little more about your pet's story (40+ characters).");
        const tones = ["green", "peach", "lilac", "sage"] as const;
        const existing = dr.editingId ? dbRef.current.pets.find((x) => x.id === dr.editingId) : undefined;
        if (dr.editingId && !existing) return fail("Listing not found.");
        const id = existing?.id ?? newId("p");

        let photos = dr.photos;
        if (sb) {
          try {
            photos = await uploadPhotos(sb, r.data.id, id, dr.photos);
          } catch (e) {
            console.error("[pawhaven] photo upload failed", e);
            return fail("We couldn’t upload your photos. Check your connection and try again.");
          }
        }

        const base = {
          name: dr.name.trim(), species: dr.species as Pet["species"], breed: dr.breed.trim(), ageMonths: Number(dr.ageMonths),
          sex: dr.sex as Pet["sex"], size: dr.size as Pet["size"], color: dr.color.trim(), city: dr.city.trim(),
          listingType: dr.listingType, fee: Number(dr.fee || 0), health: dr.health, temperament: dr.temperament,
          goodWith: dr.goodWith, story: dr.story.trim(), reasonForRehoming: dr.reasonForRehoming.trim() || undefined, photos,
          details: dr.details,
        };
        const saved: Pet = existing
          ? { ...existing, ...base, status: "pending_review", updatedAt: nowIso() }
          : {
              ...base, id, ownerId: r.data.id, ownerName: r.data.name, ownerType: r.data.accountType,
              distanceMiles: 0, status: "pending_review", tone: tones[dbRef.current.pets.length % 4],
              createdAt: nowIso(), updatedAt: nowIso(), views: 0,
            };

        if (sb) {
          const row = petToRow(saved);
          const { error } = existing ? await sb.from("pets").update(row).eq("id", id) : await sb.from("pets").insert(row);
          if (error) {
            console.error("[pawhaven] save listing failed", error);
            return fail("We couldn’t save your listing. Please try again.");
          }
        }
        update((n) => {
          if (existing) {
            const i = n.pets.findIndex((x) => x.id === id);
            if (i >= 0) n.pets[i] = saved;
          } else {
            n.pets.unshift(saved);
          }
          n.draft = null;
        });
        return ok(saved);
      },
      setPetStatus(petId, status, note) {
        update((n) => {
          const p = n.pets.find((x) => x.id === petId);
          if (p) { p.status = status; p.updatedAt = nowIso(); if (note !== undefined) p.moderationNote = note; }
        });
        sync("update listing", () =>
          sb!.from("pets").update(note !== undefined ? { status, moderation_note: note } : { status }).eq("id", petId),
        );
      },
      deletePet(petId) {
        update((n) => {
          n.pets = n.pets.filter((p) => p.id !== petId);
          n.applications = n.applications.filter((a) => a.petId !== petId);
          Object.keys(n.saved).forEach((k) => { n.saved[k] = n.saved[k].filter((x) => x !== petId); });
        });
        sync("delete listing", () => sb!.from("pets").delete().eq("id", petId));
      },

      // ── Applications ────────────────────────────────────
      submitApplication(petId, answers) {
        const r = requireUser(); if (!r.ok) return r;
        const pet = dbRef.current.pets.find((p) => p.id === petId);
        if (!pet) return fail("This pet is no longer listed.");
        if (pet.ownerId === r.data.id) return fail("You can't apply for your own listing.");
        if (dbRef.current.applications.some((a) => a.petId === petId && a.applicantId === r.data.id && a.status !== "withdrawn" && a.status !== "declined")) {
          return fail("You've already applied for this pet.");
        }
        const app: Application = { id: newId("a"), petId, applicantId: r.data.id, applicantName: r.data.name, status: "submitted", answers, createdAt: nowIso(), updatedAt: nowIso() };
        update((n) => { n.applications.unshift(app); });
        sync("send application", () =>
          sb!.from("applications").insert({ id: app.id, pet_id: petId, applicant_id: app.applicantId, status: "submitted", answers }),
        );

        // Open (or reuse) the conversation with the owner and post a first message, so the
        // "follow the conversation in your messages" step after applying actually has a thread.
        if (!blockedNow(r.data.id, pet.ownerId)) {
          let convo = dbRef.current.conversations.find(
            (c) => c.petId === petId && c.participantIds.includes(r.data.id) && c.participantIds.includes(pet.ownerId),
          );
          if (!convo) {
            const c: Conversation = { id: newId("c"), petId, participantIds: [r.data.id, pet.ownerId], messages: [], lastReadAt: {} };
            convo = c;
            update((n) => { n.conversations.unshift(c); });
            sync("start conversation", () => sb!.from("conversations").insert({ id: c.id, pet_id: petId, participant_ids: c.participantIds }));
          }
          const note = answers.message.trim();
          const text = (`Hi! I just sent an application to adopt ${pet.name}.` + (note ? `\n\n${note}` : "")).slice(0, 2000);
          const msg = { id: newId("m"), fromId: r.data.id, text, at: nowIso() };
          const convoId = convo.id;
          update((n) => {
            const c = n.conversations.find((x) => x.id === convoId);
            if (c) { c.messages.push(msg); c.lastReadAt[r.data.id] = msg.at; }
          });
          sync("send message", () => sb!.from("messages").insert({ id: msg.id, conversation_id: convoId, from_id: msg.fromId, text }));
          sync("mark read", () => sb!.rpc("mark_conversation_read", { conversation: convoId }));
        }
        return ok(app);
      },
      myApplications: () => (meId ? d.applications.filter((a) => a.applicantId === meId) : []),
      applicationsForPet: (petId) => d.applications.filter((a) => a.petId === petId),
      incomingApplications: () => {
        if (!meId) return [];
        const mine = new Set(d.pets.filter((p) => p.ownerId === meId).map((p) => p.id));
        return d.applications.filter((a) => mine.has(a.petId));
      },
      setApplicationStatus(appId, status) {
        update((n) => {
          const a = n.applications.find((x) => x.id === appId);
          if (!a) return;
          a.status = status; a.updatedAt = nowIso();
          if (status === "approved") {
            const p = n.pets.find((x) => x.id === a.petId);
            if (p) { p.status = "adopted"; p.updatedAt = nowIso(); }
          }
        });
        // Approving also marks the pet adopted — done by a database trigger.
        sync("update application", () => sb!.from("applications").update({ status }).eq("id", appId));
      },
      getApplicationDraft: (petId) => (meId ? d.applicationDrafts?.[`${meId}:${petId}`] : undefined),
      saveApplicationDraft(petId, answers) {
        const r = requireUser(); if (!r.ok) return r;
        const key = `${r.data.id}:${petId}`;
        update((n) => {
          n.applicationDrafts = { ...(n.applicationDrafts ?? {}) };
          if (answers) n.applicationDrafts[key] = answers;
          else delete n.applicationDrafts[key];
        });
        return ok(undefined);
      },

      // ── Messages ────────────────────────────────────────
      myConversations: () =>
        meId
          ? d.conversations
              .filter((c) => visibleTo(c, meId))
              .sort((a, b) => (b.messages.at(-1)?.at ?? "").localeCompare(a.messages.at(-1)?.at ?? ""))
          : [],
      startConversation(petId) {
        const r = requireUser(); if (!r.ok) return r;
        const pet = dbRef.current.pets.find((p) => p.id === petId);
        if (!pet) return fail("This pet is no longer listed.");
        if (pet.ownerId === r.data.id) return fail("This is your own listing.");
        if (blockedNow(r.data.id, pet.ownerId)) return fail("You’ve blocked this person, so you can’t message them.");
        const existing = dbRef.current.conversations.find((c) => c.petId === petId && c.participantIds.includes(r.data.id) && c.participantIds.includes(pet.ownerId));
        if (existing) return ok(existing);
        const c: Conversation = { id: newId("c"), petId, participantIds: [r.data.id, pet.ownerId], messages: [], lastReadAt: {} };
        update((n) => { n.conversations.unshift(c); });
        sync("start conversation", () => sb!.from("conversations").insert({ id: c.id, pet_id: petId, participant_ids: c.participantIds }));
        return ok(c);
      },
      startConversationWith(petId, otherUserId) {
        const r = requireUser(); if (!r.ok) return r;
        if (otherUserId === r.data.id) return fail("You can't message yourself.");
        if (!dbRef.current.pets.some((p) => p.id === petId)) return fail("This pet is no longer listed.");
        if (!dbRef.current.users.some((u) => u.id === otherUserId)) return fail("This person is no longer on Pawhaven.");
        if (blockedNow(r.data.id, otherUserId)) return fail("You’ve blocked this person, so you can’t message them.");
        const existing = dbRef.current.conversations.find((c) => c.petId === petId && c.participantIds.includes(r.data.id) && c.participantIds.includes(otherUserId));
        if (existing) return ok(existing);
        const c: Conversation = { id: newId("c"), petId, participantIds: [r.data.id, otherUserId], messages: [], lastReadAt: {} };
        update((n) => { n.conversations.unshift(c); });
        sync("start conversation", () => sb!.from("conversations").insert({ id: c.id, pet_id: petId, participant_ids: c.participantIds }));
        return ok(c);
      },
      sendMessage(conversationId, text) {
        const r = requireUser(); if (!r.ok) return r;
        const t = text.trim();
        if (!t) return fail("Message can't be empty.");
        if (t.length > 2000) return fail("Messages are limited to 2,000 characters.");
        const msg = { id: newId("m"), fromId: r.data.id, text: t, at: nowIso() };
        update((n) => {
          const c = n.conversations.find((x) => x.id === conversationId);
          if (c) { c.messages.push(msg); c.lastReadAt[r.data.id] = nowIso(); }
        });
        sync("send message", () => sb!.from("messages").insert({ id: msg.id, conversation_id: conversationId, from_id: msg.fromId, text: t }));
        sync("mark read", () => sb!.rpc("mark_conversation_read", { conversation: conversationId }));
        return ok(undefined);
      },
      markRead(conversationId) {
        if (!meId) return;
        const c = dbRef.current.conversations.find((x) => x.id === conversationId);
        const last = c?.messages.at(-1)?.at;
        if (!c || !last || (c.lastReadAt[meId] ?? "") >= last) return;
        update((n) => { const cc = n.conversations.find((x) => x.id === conversationId); if (cc) cc.lastReadAt[meId] = nowIso(); });
        sync("mark read", () => sb!.rpc("mark_conversation_read", { conversation: conversationId }));
      },
      unreadCount: () =>
        meId
          ? d.conversations.filter((c) => visibleTo(c, meId) && c.messages.some((m) => m.fromId !== meId && m.at > (c.lastReadAt[meId] ?? ""))).length
          : 0,
      getUser: (id) => d.users.find((u) => u.id === id),
      blockUser(userId) {
        const r = requireUser(); if (!r.ok) return r;
        if (userId === r.data.id) return fail("You can't block yourself.");
        if (blockedNow(r.data.id, userId)) return ok(undefined);
        update((n) => {
          n.blocks = { ...(n.blocks ?? {}) };
          n.blocks[r.data.id] = [...(n.blocks[r.data.id] ?? []), userId];
        });
        sync("block user", () => sb!.from("blocks").insert({ blocker_id: r.data.id, blocked_id: userId }));
        return ok(undefined);
      },
      isBlocked: (userId) => myBlocks.includes(userId),
      simulateReply(conversationId) {
        if (sb) return; // real people answer in Supabase mode
        const c = dbRef.current.conversations.find((x) => x.id === conversationId);
        const last = c?.messages.at(-1);
        if (!c || !last) return;
        const from = c.participantIds.find((p) => p !== last.fromId);
        // Only answer the latest message, and never on behalf of someone who blocked the sender.
        if (!from || blockedNow(from, last.fromId)) return;
        const pet = dbRef.current.pets.find((p) => p.id === c.petId);
        const text = `Thanks for your message! I'll get back to you soon${pet ? ` with more about ${pet.name}` : ""}.`;
        update((n) => {
          const cc = n.conversations.find((x) => x.id === conversationId);
          if (cc && cc.messages.at(-1)?.id === last.id) cc.messages.push({ id: uid("m"), fromId: from, text, at: nowIso() });
        });
      },

      // ── Trust & safety ──────────────────────────────────
      report({ targetType, targetId, reason, details }) {
        const r = requireUser(); if (!r.ok) return r;
        const rep: Report = { id: newId("r"), targetType, targetId, reporterId: r.data.id, reason, details: details.trim(), status: "open", createdAt: nowIso() };
        update((n) => { n.reports.unshift(rep); });
        sync("send report", () =>
          sb!.from("reports").insert({ id: rep.id, target_type: targetType, target_id: targetId, reporter_id: rep.reporterId, reason, details: rep.details }),
        );
        return ok(undefined);
      },
      setReportStatus(reportId, status) {
        update((n) => { const rp = n.reports.find((x) => x.id === reportId); if (rp) rp.status = status; });
        sync("update report", () => sb!.from("reports").update({ status }).eq("id", reportId));
      },
      submitTicket(topic, message) {
        const id = newId("t");
        update((n) => { n.tickets.unshift({ id, userId: meId, topic, message: message.trim(), createdAt: nowIso() }); });
        sync("send support request", () => sb!.from("support_tickets").insert({ id, user_id: meId, topic, message: message.trim() }));
      },

      resetDemoData() {
        if (sb) return; // never wipe the real database from the browser
        const seed = createSeed();
        update((n) => { Object.assign(n, seed); });
      },
    };
  }, [db, ready, syncError, recovery, update, refresh, sync]);

  return <StoreContext.Provider value={value}>{children}</StoreContext.Provider>;
}

export function useStore(): StoreValue {
  const ctx = useContext(StoreContext);
  if (!ctx) throw new Error("useStore must be used inside <StoreProvider>");
  return ctx;
}
