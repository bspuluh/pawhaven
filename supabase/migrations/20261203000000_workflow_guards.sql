-- PawHaven — workflow guards (runs after 20261202000000_init.sql).
--
-- Closes gaps where a user calling the API directly could skip a step of the workflow:
--   1. Owners could put an unreviewed listing live (pending_review -> paused -> active, or -> adopted).
--   2. Editing an approved listing kept it live without a new review.
--   3. People could apply to listings that aren't open (pending, paused, adopted).
--   4. A pet could get more than one approved adopter; other open applications stayed open.
--   5. Blocking only stopped the blocker; the blocked user could keep messaging them.

-- ─────────────────────────────────────────────────────────────
-- 1 + 2. Listing status rules for owners (admins can still do anything)
--
--   active   <-> paused        (pause / resume an approved listing)
--   active | paused -> adopted
--   any      -> pending_review (resubmit)
--   editing the content of an active / paused / adopted listing sends it back to pending_review
-- ─────────────────────────────────────────────────────────────

create or replace function public.guard_pet_update()
returns trigger
language plpgsql security definer set search_path = public
as $$
declare
  content_changed boolean;
begin
  new.updated_at := now();
  if public.is_admin() or auth.uid() is null then
    return new;
  end if;

  if new.owner_id <> old.owner_id then
    raise exception 'You can''t transfer a listing.';
  end if;
  -- Owners can't touch view counts or moderator notes.
  new.views := old.views;
  new.moderation_note := old.moderation_note;

  if new.status <> old.status then
    if new.status = 'active' and old.status <> 'paused' then
      raise exception 'Listings go live after review.';
    elsif new.status = 'paused' and old.status <> 'active' then
      raise exception 'Only a live listing can be paused.';
    elsif new.status = 'adopted' and old.status not in ('active', 'paused') then
      raise exception 'Only a live listing can be marked adopted.';
    elsif new.status in ('rejected', 'draft') then
      raise exception 'You can''t set a listing to %.', new.status;
    end if;
  end if;

  content_changed :=
    (new.name, new.species, new.breed, new.age_months, new.sex, new.size, new.color, new.city,
     new.listing_type, new.fee, new.health, new.details, new.temperament, new.good_with,
     new.story, new.reason_for_rehoming, new.photos)
    is distinct from
    (old.name, old.species, old.breed, old.age_months, old.sex, old.size, old.color, old.city,
     old.listing_type, old.fee, old.health, old.details, old.temperament, old.good_with,
     old.story, old.reason_for_rehoming, old.photos);

  if content_changed and old.status in ('active', 'paused', 'adopted') then
    new.status := 'pending_review';
  end if;
  return new;
end;
$$;

-- ─────────────────────────────────────────────────────────────
-- 3. Only apply to listings that are open
-- ─────────────────────────────────────────────────────────────

create or replace function public.pet_status(p uuid)
returns text
language sql stable security definer set search_path = public
as $$ select status from public.pets where id = p; $$;

drop policy if exists "apply for someone else's pet" on public.applications;
create policy "apply for someone else's pet" on public.applications for insert to authenticated
  with check (
    applicant_id = auth.uid()
    and status = 'submitted'
    and public.pet_owner(pet_id) <> auth.uid()
    and public.pet_status(pet_id) = 'active'
  );

-- ─────────────────────────────────────────────────────────────
-- 4. One approved adopter per pet; approving closes the other open applications
-- ─────────────────────────────────────────────────────────────

create unique index if not exists applications_one_approved
  on public.applications (pet_id)
  where status = 'approved';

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
    if old.status in ('withdrawn', 'declined') then
      raise exception 'This application is closed.';
    end if;
    if exists (select 1 from public.applications
                where pet_id = new.pet_id and status = 'approved' and id <> new.id) then
      raise exception 'This pet already has an approved adopter.';
    end if;
    if public.pet_status(new.pet_id) not in ('active', 'paused') then
      raise exception 'This listing isn''t open for adoption right now.';
    end if;
    -- Close every other open application for this pet, then mark the pet adopted.
    update public.applications
       set status = 'declined'
     where pet_id = new.pet_id and id <> new.id
       and status in ('submitted', 'in_review', 'meet_greet');
    update public.pets set status = 'adopted', updated_at = now() where id = new.pet_id;
  end if;
  return new;
end;
$$;

-- ─────────────────────────────────────────────────────────────
-- 5. Blocking works both ways
-- ─────────────────────────────────────────────────────────────

create or replace function public.blocked_either_way(a uuid, b uuid)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.blocks
     where (blocker_id = a and blocked_id = b) or (blocker_id = b and blocked_id = a)
  );
$$;

drop policy if exists "start a conversation" on public.conversations;
create policy "start a conversation" on public.conversations for insert to authenticated
  with check (
    auth.uid() = any (participant_ids)
    and participant_ids[1] <> participant_ids[2]
    and not public.blocked_either_way(auth.uid(), (select p from unnest(participant_ids) p where p <> auth.uid() limit 1))
  );

drop policy if exists "send messages in my conversations" on public.messages;
create policy "send messages in my conversations" on public.messages for insert to authenticated
  with check (
    from_id = auth.uid()
    and public.is_participant(conversation_id)
    and not exists (
      select 1 from public.conversations c, unnest(c.participant_ids) other
       where c.id = conversation_id and other <> auth.uid() and public.blocked_either_way(auth.uid(), other)
    )
  );

grant execute on function public.pet_status(uuid) to authenticated;
grant execute on function public.blocked_either_way(uuid, uuid) to authenticated;
