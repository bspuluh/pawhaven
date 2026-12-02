-- PawHaven — initial schema for Supabase (Postgres + Auth + Storage).
-- Run once in the Supabase SQL editor (or `supabase db push`).
-- Every table has Row Level Security on; the browser only ever uses the anon key.


-- ─────────────────────────────────────────────────────────────
-- Profiles
-- ─────────────────────────────────────────────────────────────

-- Public part of a user: visible to everyone (owner names on listings, chat partners).
create table public.profiles (
  id             uuid primary key references auth.users (id) on delete cascade,
  name           text not null default '',
  city           text not null default '',
  bio            text,
  role           text not null default 'user' check (role in ('user', 'admin')),
  account_type   text not null default 'private' check (account_type in ('private', 'shelter')),
  email_verified boolean not null default false,
  created_at     timestamptz not null default now()
);

-- Private part: only the user themself and admins can read it.
create table public.profile_private (
  id          uuid primary key references public.profiles (id) on delete cascade,
  email       text not null,
  phone       text,
  preferences jsonb not null default
    '{"emailNotifications": true, "messageNotifications": true, "showCity": true, "profileVisible": true}'::jsonb
);

create or replace function public.is_admin()
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

-- Create the profile rows when someone signs up. Name/city/account type come from signUp() metadata.
create or replace function public.handle_new_user()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles (id, name, city, account_type, email_verified)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'name', ''),
    coalesce(new.raw_user_meta_data ->> 'city', ''),
    case when new.raw_user_meta_data ->> 'account_type' = 'shelter' then 'shelter' else 'private' end,
    new.email_confirmed_at is not null
  );
  insert into public.profile_private (id, email) values (new.id, coalesce(new.email, ''));
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Keep email + verified flag in sync when the user confirms or changes their email.
create or replace function public.handle_user_updated()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  update public.profiles set email_verified = new.email_confirmed_at is not null where id = new.id;
  update public.profile_private set email = coalesce(new.email, email) where id = new.id;
  return new;
end;
$$;

create trigger on_auth_user_updated
  after update of email, email_confirmed_at on auth.users
  for each row execute function public.handle_user_updated();

-- ─────────────────────────────────────────────────────────────
-- Pets (listings)
-- ─────────────────────────────────────────────────────────────

create table public.pets (
  id                  uuid primary key default gen_random_uuid(),
  owner_id            uuid not null references public.profiles (id) on delete cascade,
  name                text not null,
  species             text not null check (species in ('dog', 'cat', 'small', 'bird')),
  breed               text not null default '',
  age_months          integer not null default 0 check (age_months >= 0),
  sex                 text not null check (sex in ('female', 'male')),
  size                text not null check (size in ('small', 'medium', 'large')),
  color               text not null default '',
  city                text not null default '',
  distance_miles      numeric not null default 0,
  listing_type        text not null default 'rehoming' check (listing_type in ('adoption', 'rehoming')),
  fee                 numeric not null default 0 check (fee >= 0),
  status              text not null default 'pending_review'
                        check (status in ('draft', 'pending_review', 'active', 'paused', 'adopted', 'rejected')),
  tone                text not null default 'green' check (tone in ('green', 'peach', 'lilac', 'sage')),
  health              jsonb not null default '{}'::jsonb,
  details             jsonb,
  temperament         text[] not null default '{}',
  good_with           text[] not null default '{}',
  story               text not null default '',
  reason_for_rehoming text,
  photos              text[] not null default '{}',
  views               integer not null default 0,
  moderation_note     text,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);
create index pets_owner_idx on public.pets (owner_id);
create index pets_status_idx on public.pets (status);

-- Owners can pause / resume / mark adopted / edit, but cannot approve their own listing,
-- change moderation notes or inflate view counts. Admins can do anything.
create or replace function public.guard_pet_update()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  new.updated_at := now();
  if public.is_admin() or auth.uid() is null then
    return new;
  end if;
  if new.owner_id <> old.owner_id then
    raise exception 'You can''t transfer a listing.';
  end if;
  if new.views <> old.views then
    new.views := old.views;
  end if;
  if new.moderation_note is distinct from old.moderation_note then
    new.moderation_note := old.moderation_note;
  end if;
  if new.status <> old.status then
    if new.status = 'active' and old.status <> 'paused' then
      raise exception 'Listings go live after review.';
    end if;
    if new.status = 'rejected' then
      raise exception 'Only moderators can reject listings.';
    end if;
  end if;
  return new;
end;
$$;

create trigger pets_guard_update
  before update on public.pets
  for each row execute function public.guard_pet_update();

create or replace function public.increment_pet_views(pet_id uuid)
returns void
language sql security definer set search_path = public
as $$
  update public.pets set views = views + 1 where id = pet_id and status = 'active';
$$;

-- ─────────────────────────────────────────────────────────────
-- Saved pets & blocks
-- ─────────────────────────────────────────────────────────────

create table public.saved_pets (
  user_id    uuid not null references public.profiles (id) on delete cascade,
  pet_id     uuid not null references public.pets (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, pet_id)
);

create table public.blocks (
  blocker_id uuid not null references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

-- ─────────────────────────────────────────────────────────────
-- Adoption applications
-- ─────────────────────────────────────────────────────────────

create table public.applications (
  id           uuid primary key default gen_random_uuid(),
  pet_id       uuid not null references public.pets (id) on delete cascade,
  applicant_id uuid not null references public.profiles (id) on delete cascade,
  status       text not null default 'submitted'
                 check (status in ('submitted', 'in_review', 'meet_greet', 'approved', 'declined', 'withdrawn')),
  answers      jsonb not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create index applications_pet_idx on public.applications (pet_id);
create index applications_applicant_idx on public.applications (applicant_id);
-- One open application per person per pet.
create unique index applications_one_open
  on public.applications (pet_id, applicant_id)
  where status not in ('withdrawn', 'declined');

create or replace function public.pet_owner(p uuid)
returns uuid
language sql stable security definer set search_path = public
as $$ select owner_id from public.pets where id = p; $$;

-- Applicant may only withdraw; the pet owner moves it through review. Approving marks the pet adopted.
create or replace function public.guard_application_update()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  new.updated_at := now();
  if new.pet_id <> old.pet_id or new.applicant_id <> old.applicant_id then
    raise exception 'Application can''t be moved.';
  end if;
  if not public.is_admin() and auth.uid() is not null then
    if auth.uid() = old.applicant_id and auth.uid() <> public.pet_owner(old.pet_id) then
      if new.status <> old.status and new.status <> 'withdrawn' then
        raise exception 'You can only withdraw your application.';
      end if;
    elsif auth.uid() = public.pet_owner(old.pet_id) then
      if new.answers <> old.answers then
        raise exception 'Only the applicant can change their answers.';
      end if;
      if new.status = 'withdrawn' then
        raise exception 'Only the applicant can withdraw.';
      end if;
    end if;
  end if;
  if new.status = 'approved' and old.status <> 'approved' then
    update public.pets set status = 'adopted', updated_at = now() where id = new.pet_id;
  end if;
  return new;
end;
$$;

create trigger applications_guard_update
  before update on public.applications
  for each row execute function public.guard_application_update();

-- ─────────────────────────────────────────────────────────────
-- Messaging
-- ─────────────────────────────────────────────────────────────

create table public.conversations (
  id              uuid primary key default gen_random_uuid(),
  pet_id          uuid references public.pets (id) on delete set null,
  participant_ids uuid[] not null check (cardinality(participant_ids) = 2),
  last_read_at    jsonb not null default '{}'::jsonb, -- { "<userId>": "<iso time>" }
  created_at      timestamptz not null default now()
);
create index conversations_participants_idx on public.conversations using gin (participant_ids);

create table public.messages (
  id              uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations (id) on delete cascade,
  from_id         uuid not null references public.profiles (id) on delete cascade,
  text            text not null check (char_length(text) between 1 and 2000),
  at              timestamptz not null default now()
);
create index messages_conversation_idx on public.messages (conversation_id, at);

create or replace function public.is_participant(c uuid)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (select 1 from public.conversations where id = c and auth.uid() = any (participant_ids));
$$;

create or replace function public.has_blocked(blocker uuid, blocked uuid)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (select 1 from public.blocks where blocker_id = blocker and blocked_id = blocked);
$$;

-- Marks a conversation read for the caller only (other participants' timestamps are untouched).
create or replace function public.mark_conversation_read(conversation uuid)
returns void
language sql security definer set search_path = public
as $$
  update public.conversations
     set last_read_at = last_read_at || jsonb_build_object(auth.uid()::text, to_jsonb(now()))
   where id = conversation and auth.uid() = any (participant_ids);
$$;

-- ─────────────────────────────────────────────────────────────
-- Trust & safety
-- ─────────────────────────────────────────────────────────────

create table public.reports (
  id          uuid primary key default gen_random_uuid(),
  target_type text not null check (target_type in ('pet', 'user', 'message')),
  target_id   text not null,
  reporter_id uuid references public.profiles (id) on delete set null,
  reason      text not null check (reason in ('scam', 'animal_welfare', 'inappropriate', 'selling_for_profit', 'other')),
  details     text not null default '',
  status      text not null default 'open' check (status in ('open', 'resolved', 'dismissed')),
  created_at  timestamptz not null default now()
);

create table public.support_tickets (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid references public.profiles (id) on delete set null,
  topic      text not null,
  message    text not null,
  created_at timestamptz not null default now()
);

-- Lets a signed-in user delete their own account (cascades to all their data).
create or replace function public.delete_my_account()
returns void
language sql security definer set search_path = public, auth
as $$
  delete from auth.users where id = auth.uid();
$$;

-- ─────────────────────────────────────────────────────────────
-- Privileges + Row Level Security
-- ─────────────────────────────────────────────────────────────

alter table public.profiles        enable row level security;
alter table public.profile_private enable row level security;
alter table public.pets            enable row level security;
alter table public.saved_pets      enable row level security;
alter table public.blocks          enable row level security;
alter table public.applications    enable row level security;
alter table public.conversations   enable row level security;
alter table public.messages        enable row level security;
alter table public.reports         enable row level security;
alter table public.support_tickets enable row level security;

-- Explicit API grants (works whether or not the project auto-grants new tables). RLS still filters every row.
grant usage on schema public to anon, authenticated;
grant select on all tables in schema public to anon, authenticated;
grant insert, update, delete on all tables in schema public to authenticated;
grant insert on public.support_tickets to anon;
grant execute on function public.increment_pet_views(uuid) to anon, authenticated;
grant execute on function public.mark_conversation_read(uuid) to authenticated;

-- Users may edit only the harmless columns of their own profile (never `role`).
revoke update on public.profiles from anon, authenticated;
grant update (name, city, bio) on public.profiles to authenticated;
revoke update on public.profile_private from anon, authenticated;
grant update (phone, preferences) on public.profile_private to authenticated;

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- profiles
create policy "profiles are public" on public.profiles for select using (true);
create policy "edit own profile" on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());
create policy "admins edit profiles" on public.profiles for update to authenticated using (public.is_admin());

-- profile_private
create policy "read own private profile" on public.profile_private for select to authenticated
  using (id = auth.uid() or public.is_admin());
create policy "edit own private profile" on public.profile_private for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- pets
create policy "public listings are visible" on public.pets for select
  using (status in ('active', 'paused', 'adopted') or owner_id = auth.uid() or public.is_admin());
create policy "create own listing" on public.pets for insert to authenticated
  with check (owner_id = auth.uid() and status = 'pending_review');
create policy "edit own listing" on public.pets for update to authenticated
  using (owner_id = auth.uid() or public.is_admin());
create policy "delete own listing" on public.pets for delete to authenticated
  using (owner_id = auth.uid() or public.is_admin());

-- saved_pets
create policy "own saved pets" on public.saved_pets for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- blocks
create policy "own blocks" on public.blocks for all to authenticated
  using (blocker_id = auth.uid()) with check (blocker_id = auth.uid());

-- applications
create policy "see applications I sent or received" on public.applications for select to authenticated
  using (applicant_id = auth.uid() or public.pet_owner(pet_id) = auth.uid() or public.is_admin());
create policy "apply for someone else's pet" on public.applications for insert to authenticated
  with check (
    applicant_id = auth.uid()
    and status = 'submitted'
    and public.pet_owner(pet_id) <> auth.uid()
  );
create policy "update applications I sent or received" on public.applications for update to authenticated
  using (applicant_id = auth.uid() or public.pet_owner(pet_id) = auth.uid() or public.is_admin());

-- conversations
create policy "see my conversations" on public.conversations for select to authenticated
  using (auth.uid() = any (participant_ids) or public.is_admin());
create policy "start a conversation" on public.conversations for insert to authenticated
  with check (
    auth.uid() = any (participant_ids)
    and participant_ids[1] <> participant_ids[2]
    and not public.has_blocked(auth.uid(), (select p from unnest(participant_ids) p where p <> auth.uid() limit 1))
  );

-- messages
create policy "read messages in my conversations" on public.messages for select to authenticated
  using (public.is_participant(conversation_id) or public.is_admin());
create policy "send messages in my conversations" on public.messages for insert to authenticated
  with check (
    from_id = auth.uid()
    and public.is_participant(conversation_id)
    and not exists (
      select 1 from public.conversations c, unnest(c.participant_ids) other
      where c.id = conversation_id and other <> auth.uid() and public.has_blocked(auth.uid(), other)
    )
  );

-- reports
create policy "file a report" on public.reports for insert to authenticated
  with check (reporter_id = auth.uid() and status = 'open');
create policy "see my reports" on public.reports for select to authenticated
  using (reporter_id = auth.uid() or public.is_admin());
create policy "admins handle reports" on public.reports for update to authenticated using (public.is_admin());

-- support tickets (logged-out visitors can contact support too)
create policy "send a ticket" on public.support_tickets for insert
  with check (user_id is null or user_id = auth.uid());
create policy "see my tickets" on public.support_tickets for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

-- ─────────────────────────────────────────────────────────────
-- Realtime: new messages / applications reach the other side without a reload.
-- ─────────────────────────────────────────────────────────────

alter publication supabase_realtime add table public.messages, public.conversations, public.applications;

-- ─────────────────────────────────────────────────────────────
-- Storage: public bucket for listing photos, each user writes only into their own folder.
-- ─────────────────────────────────────────────────────────────

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('pet-photos', 'pet-photos', true, 5242880, array['image/jpeg', 'image/png', 'image/webp', 'image/gif'])
on conflict (id) do nothing;

create policy "upload own pet photos" on storage.objects for insert to authenticated
  with check (bucket_id = 'pet-photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "delete own pet photos" on storage.objects for delete to authenticated
  using (bucket_id = 'pet-photos' and (storage.foldername(name))[1] = auth.uid()::text);
