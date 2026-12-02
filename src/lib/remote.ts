/**
 * Supabase ⇄ app mapping. The database uses snake_case tables (see supabase/migrations);
 * the app keeps using the camelCase `DB` shape from ./types, so pages didn't have to change.
 */

import type { SupabaseClient } from "@supabase/supabase-js";
import { PHOTO_BUCKET } from "./supabase";
import type { Application, Conversation, DB, Pet, Report, SupportTicket, User } from "./types";

const iso = (v: string | null | undefined) => (v ? new Date(v).toISOString() : "");

const defaultPrefs: User["preferences"] = {
  emailNotifications: true,
  messageNotifications: true,
  showCity: true,
  profileVisible: true,
};

interface ProfileRow {
  id: string;
  name: string;
  city: string;
  bio: string | null;
  role: User["role"];
  account_type: User["accountType"];
  email_verified: boolean;
  created_at: string;
}
interface PrivateRow {
  id: string;
  email: string;
  phone: string | null;
  preferences: Partial<User["preferences"]> | null;
}
export interface PetRow {
  id: string;
  owner_id: string;
  name: string;
  species: Pet["species"];
  breed: string;
  age_months: number;
  sex: Pet["sex"];
  size: Pet["size"];
  color: string;
  city: string;
  distance_miles: number | string;
  listing_type: Pet["listingType"];
  fee: number | string;
  status: Pet["status"];
  tone: Pet["tone"];
  health: Pet["health"];
  details: Pet["details"] | null;
  temperament: string[];
  good_with: string[];
  story: string;
  reason_for_rehoming: string | null;
  photos: string[];
  views: number;
  moderation_note: string | null;
  created_at: string;
  updated_at: string;
}
interface ApplicationRow {
  id: string;
  pet_id: string;
  applicant_id: string;
  status: Application["status"];
  answers: Application["answers"];
  created_at: string;
  updated_at: string;
}
interface ConversationRow {
  id: string;
  pet_id: string | null;
  participant_ids: [string, string];
  last_read_at: Record<string, string> | null;
}
interface MessageRow {
  id: string;
  conversation_id: string;
  from_id: string;
  text: string;
  at: string;
}
interface ReportRow {
  id: string;
  target_type: Report["targetType"];
  target_id: string;
  reporter_id: string | null;
  reason: Report["reason"];
  details: string;
  status: Report["status"];
  created_at: string;
}
interface TicketRow {
  id: string;
  user_id: string | null;
  topic: string;
  message: string;
  created_at: string;
}

/** Throws on a Supabase error so callers can treat every query the same way. */
function rows<T>(res: { data: unknown; error: { message: string } | null }): T[] {
  if (res.error) throw new Error(res.error.message);
  return (res.data as T[] | null) ?? [];
}

export type RemoteSlice = Pick<DB, "users" | "pets" | "applications" | "conversations" | "reports" | "tickets" | "saved" | "blocks" | "sessionUserId">;

/** Loads everything the signed-in (or anonymous) visitor is allowed to see. RLS does the filtering. */
export async function fetchAll(sb: SupabaseClient, userId: string | null): Promise<RemoteSlice> {
  const none = Promise.resolve({ data: [], error: null });
  const signedIn = !!userId;
  const [profiles, privates, pets, apps, convos, msgs, saved, blocks, reports, tickets] = await Promise.all([
    sb.from("profiles").select("*"),
    signedIn ? sb.from("profile_private").select("*") : none,
    sb.from("pets").select("*").order("created_at", { ascending: false }),
    signedIn ? sb.from("applications").select("*").order("created_at", { ascending: false }) : none,
    signedIn ? sb.from("conversations").select("*").order("created_at", { ascending: false }) : none,
    signedIn ? sb.from("messages").select("*").order("at", { ascending: true }) : none,
    signedIn ? sb.from("saved_pets").select("pet_id").eq("user_id", userId) : none,
    signedIn ? sb.from("blocks").select("blocked_id").eq("blocker_id", userId) : none,
    signedIn ? sb.from("reports").select("*").order("created_at", { ascending: false }) : none,
    signedIn ? sb.from("support_tickets").select("*").order("created_at", { ascending: false }) : none,
  ]);

  const privById = new Map(rows<PrivateRow>(privates).map((p) => [p.id, p]));
  const users: User[] = rows<ProfileRow>(profiles).map((p) => {
    const priv = privById.get(p.id);
    return {
      id: p.id,
      name: p.name,
      email: priv?.email ?? "",
      password: "", // Supabase Auth owns passwords; never on the client
      city: p.city,
      phone: priv?.phone ?? undefined,
      bio: p.bio ?? undefined,
      role: p.role,
      accountType: p.account_type,
      emailVerified: p.email_verified,
      createdAt: iso(p.created_at),
      preferences: { ...defaultPrefs, ...(priv?.preferences ?? {}) },
    };
  });
  const userById = new Map(users.map((u) => [u.id, u]));

  const messagesByConvo = new Map<string, Conversation["messages"]>();
  for (const m of rows<MessageRow>(msgs)) {
    const list = messagesByConvo.get(m.conversation_id) ?? [];
    list.push({ id: m.id, fromId: m.from_id, text: m.text, at: iso(m.at) });
    messagesByConvo.set(m.conversation_id, list);
  }

  return {
    sessionUserId: userId,
    users,
    pets: rows<PetRow>(pets).map((r) => petFromRow(r, userById.get(r.owner_id))),
    applications: rows<ApplicationRow>(apps).map((a) => ({
      id: a.id,
      petId: a.pet_id,
      applicantId: a.applicant_id,
      applicantName: userById.get(a.applicant_id)?.name ?? a.answers?.fullName ?? "Applicant",
      status: a.status,
      answers: a.answers,
      createdAt: iso(a.created_at),
      updatedAt: iso(a.updated_at),
    })),
    conversations: rows<ConversationRow>(convos).map((c) => ({
      id: c.id,
      petId: c.pet_id ?? "",
      participantIds: c.participant_ids,
      messages: messagesByConvo.get(c.id) ?? [],
      lastReadAt: Object.fromEntries(Object.entries(c.last_read_at ?? {}).map(([k, v]) => [k, iso(v)])),
    })),
    reports: rows<ReportRow>(reports).map((r) => ({
      id: r.id,
      targetType: r.target_type,
      targetId: r.target_id,
      reporterId: r.reporter_id ?? "",
      reason: r.reason,
      details: r.details,
      status: r.status,
      createdAt: iso(r.created_at),
    })),
    tickets: rows<TicketRow>(tickets).map(
      (t): SupportTicket => ({ id: t.id, userId: t.user_id, topic: t.topic, message: t.message, createdAt: iso(t.created_at) }),
    ),
    saved: userId ? { [userId]: rows<{ pet_id: string }>(saved).map((s) => s.pet_id) } : {},
    blocks: userId ? { [userId]: rows<{ blocked_id: string }>(blocks).map((b) => b.blocked_id) } : {},
  };
}

export function petFromRow(r: PetRow, owner?: User): Pet {
  return {
    id: r.id,
    name: r.name,
    species: r.species,
    breed: r.breed,
    ageMonths: r.age_months,
    sex: r.sex,
    size: r.size,
    color: r.color,
    city: r.city,
    distanceMiles: Number(r.distance_miles),
    listingType: r.listing_type,
    fee: Number(r.fee),
    ownerId: r.owner_id,
    ownerName: owner?.name ?? "Pawhaven member",
    ownerType: owner?.accountType ?? "private",
    status: r.status,
    tone: r.tone,
    health: r.health,
    details: r.details ?? undefined,
    temperament: r.temperament,
    goodWith: r.good_with,
    story: r.story,
    reasonForRehoming: r.reason_for_rehoming ?? undefined,
    photos: r.photos,
    createdAt: iso(r.created_at),
    updatedAt: iso(r.updated_at),
    views: r.views,
    moderationNote: r.moderation_note ?? undefined,
  };
}

/** Columns a listing owner writes when creating or editing a pet. */
export function petToRow(p: Pet) {
  return {
    id: p.id,
    owner_id: p.ownerId,
    name: p.name,
    species: p.species,
    breed: p.breed,
    age_months: p.ageMonths,
    sex: p.sex,
    size: p.size,
    color: p.color,
    city: p.city,
    distance_miles: p.distanceMiles,
    listing_type: p.listingType,
    fee: p.fee,
    status: p.status,
    tone: p.tone,
    health: p.health,
    details: p.details ?? null,
    temperament: p.temperament,
    good_with: p.goodWith,
    story: p.story,
    reason_for_rehoming: p.reasonForRehoming ?? null,
    photos: p.photos,
  };
}

/** Uploads any `data:` photos to Storage and returns the list with public URLs in their place. */
export async function uploadPhotos(sb: SupabaseClient, userId: string, petId: string, photos: string[]): Promise<string[]> {
  const out: string[] = [];
  for (const [i, src] of photos.entries()) {
    if (!src.startsWith("data:")) {
      out.push(src);
      continue;
    }
    const blob = await (await fetch(src)).blob();
    const ext = blob.type.split("/")[1]?.replace("jpeg", "jpg") || "jpg";
    const path = `${userId}/${petId}/${Date.now()}-${i}.${ext}`;
    const { error } = await sb.storage.from(PHOTO_BUCKET).upload(path, blob, { contentType: blob.type, upsert: false });
    if (error) throw new Error(error.message);
    out.push(sb.storage.from(PHOTO_BUCKET).getPublicUrl(path).data.publicUrl);
  }
  return out;
}
