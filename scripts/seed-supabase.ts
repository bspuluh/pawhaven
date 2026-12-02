/**
 * Optional: fills a Supabase project with the same demo data the offline mode uses
 * (7 accounts incl. an admin, 14 listings, applications, conversations, reports).
 *
 *   SUPABASE_URL=... SUPABASE_SERVICE_ROLE_KEY=... npm run seed
 *
 * Uses the service-role key, so run it only from your own machine — never ship that key to the browser.
 * Safe to run again: accounts are reused and rows are upserted with stable ids.
 */

import { createHash } from "node:crypto";
import { createClient } from "@supabase/supabase-js";
import { createSeed, DEMO_PASSWORD } from "../src/lib/seed";

const url = process.env.SUPABASE_URL ?? process.env.NEXT_PUBLIC_SUPABASE_URL;
const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
if (!url || !serviceKey) {
  console.error("Set SUPABASE_URL (or NEXT_PUBLIC_SUPABASE_URL) and SUPABASE_SERVICE_ROLE_KEY first.");
  process.exit(1);
}

const sb = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });

/** Stable uuid for a demo id like "p_luna", so re-running the seed updates instead of duplicating. */
const stableId = (id: string) => {
  const h = createHash("sha1").update(`pawhaven:${id}`).digest("hex");
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-5${h.slice(13, 16)}-a${h.slice(17, 20)}-${h.slice(20, 32)}`;
};

function must<R extends { data: unknown; error: { message: string } | null }>(res: R, what: string): NonNullable<Extract<R, { error: null }>["data"]> {
  if (res.error) throw new Error(`${what}: ${res.error.message}`);
  return res.data as NonNullable<Extract<R, { error: null }>["data"]>;
}

async function main() {
  const seed = createSeed();

  // 1. Auth users (reuse existing ones by email).
  const existing = must(await sb.auth.admin.listUsers({ perPage: 1000 }), "list users").users;
  const userId = new Map<string, string>();
  for (const u of seed.users) {
    let id = existing.find((x) => x.email?.toLowerCase() === u.email.toLowerCase())?.id;
    if (!id) {
      const created = must(
        await sb.auth.admin.createUser({
          email: u.email,
          password: DEMO_PASSWORD,
          email_confirm: true,
          user_metadata: { name: u.name, city: u.city, account_type: u.accountType },
        }),
        `create ${u.email}`,
      );
      id = created.user.id;
      console.log(`  + user ${u.email}`);
    }
    userId.set(u.id, id);
    must(
      await sb.from("profiles").update({ name: u.name, city: u.city, bio: u.bio ?? null, role: u.role, account_type: u.accountType, email_verified: true, created_at: u.createdAt }).eq("id", id),
      `profile ${u.email}`,
    );
    must(await sb.from("profile_private").update({ phone: u.phone ?? null, preferences: u.preferences }).eq("id", id), `private ${u.email}`);
  }
  const U = (id: string) => userId.get(id)!;

  // 2. Listings
  must(
    await sb.from("pets").upsert(
      seed.pets.map((p) => ({
        id: stableId(p.id), owner_id: U(p.ownerId), name: p.name, species: p.species, breed: p.breed, age_months: p.ageMonths,
        sex: p.sex, size: p.size, color: p.color, city: p.city, distance_miles: p.distanceMiles, listing_type: p.listingType,
        fee: p.fee, status: p.status, tone: p.tone, health: p.health, details: p.details ?? null, temperament: p.temperament,
        good_with: p.goodWith, story: p.story, reason_for_rehoming: p.reasonForRehoming ?? null, photos: p.photos,
        views: p.views, moderation_note: p.moderationNote ?? null, created_at: p.createdAt, updated_at: p.updatedAt,
      })),
    ),
    "pets",
  );

  // 3. Applications (status set directly; the service role bypasses the review triggers' user checks)
  must(
    await sb.from("applications").upsert(
      seed.applications.map((a) => ({
        id: stableId(a.id), pet_id: stableId(a.petId), applicant_id: U(a.applicantId), status: a.status,
        answers: a.answers, created_at: a.createdAt, updated_at: a.updatedAt,
      })),
    ),
    "applications",
  );

  // 4. Conversations + messages
  must(
    await sb.from("conversations").upsert(
      seed.conversations.map((c) => ({
        id: stableId(c.id), pet_id: stableId(c.petId), participant_ids: c.participantIds.map(U),
        last_read_at: Object.fromEntries(Object.entries(c.lastReadAt).map(([k, v]) => [U(k), v])),
      })),
    ),
    "conversations",
  );
  must(
    await sb.from("messages").upsert(
      seed.conversations.flatMap((c) =>
        c.messages.map((m) => ({ id: stableId(m.id), conversation_id: stableId(c.id), from_id: U(m.fromId), text: m.text, at: m.at })),
      ),
    ),
    "messages",
  );

  // 5. Reports + saved pets
  must(
    await sb.from("reports").upsert(
      seed.reports.map((r) => ({
        id: stableId(r.id), target_type: r.targetType,
        target_id: r.targetType === "user" ? U(r.targetId) : stableId(r.targetId),
        reporter_id: U(r.reporterId), reason: r.reason, details: r.details, status: r.status, created_at: r.createdAt,
      })),
    ),
    "reports",
  );
  must(
    await sb.from("saved_pets").upsert(
      Object.entries(seed.saved).flatMap(([uid, petIds]) => petIds.map((p) => ({ user_id: U(uid), pet_id: stableId(p) }))),
    ),
    "saved pets",
  );

  console.log(`Done: ${seed.users.length} users, ${seed.pets.length} pets, ${seed.applications.length} applications.`);
  console.log(`Log in as demo@pawhaven.app or admin@pawhaven.app with password "${DEMO_PASSWORD}".`);
}

main().catch((e) => {
  console.error(e instanceof Error ? e.message : e);
  process.exit(1);
});
