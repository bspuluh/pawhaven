-- PawHaven — sample data (data contoh).
-- Run AFTER supabase/migrations/20261202000000_init.sql.
-- Generated from src/lib/seed.ts, the same demo data the offline mode uses.
--
-- Contents: 7 users (1 admin, 2 shelters), 14 pet listings, 5 adoption applications,
--           3 conversations / 7 messages, 3 reports, saved pets.
-- All demo accounts use the password 'pawhaven123'. Do NOT run this on a production database open to the public.
-- Ids are fixed uuids, so running it twice does nothing extra (on conflict do nothing).

begin;

-- 1. Users (Supabase Auth). The on_auth_user_created trigger creates profiles + profile_private.
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token, email_change, email_change_token_new)
values ('00000000-0000-0000-0000-000000000000', '73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'authenticated', 'authenticated', 'demo@pawhaven.app', extensions.crypt('pawhaven123', extensions.gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"name":"Alex Rivera","city":"Austin, TX","account_type":"private"}'::jsonb, '2026-07-13T10:00:00.000Z', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
values ('73a8c6cf-db84-5c59-a20e-1a61a99b2a58', '73a8c6cf-db84-5c59-a20e-1a61a99b2a58', '73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'email', '{"sub":"73a8c6cf-db84-5c59-a20e-1a61a99b2a58","email":"demo@pawhaven.app","email_verified":true}'::jsonb, now(), now(), now())
on conflict do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token, email_change, email_change_token_new)
values ('00000000-0000-0000-0000-000000000000', 'dba9951e-36f8-5f54-ad01-875bd115c052', 'authenticated', 'authenticated', 'admin@pawhaven.app', extensions.crypt('pawhaven123', extensions.gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"name":"Sam Okafor","city":"Austin, TX","account_type":"private"}'::jsonb, '2025-10-06T10:00:00.000Z', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
values ('dba9951e-36f8-5f54-ad01-875bd115c052', 'dba9951e-36f8-5f54-ad01-875bd115c052', 'dba9951e-36f8-5f54-ad01-875bd115c052', 'email', '{"sub":"dba9951e-36f8-5f54-ad01-875bd115c052","email":"admin@pawhaven.app","email_verified":true}'::jsonb, now(), now(), now())
on conflict do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token, email_change, email_change_token_new)
values ('00000000-0000-0000-0000-000000000000', 'b670e192-ba46-5e62-ab3a-d4b90cd9c6da', 'authenticated', 'authenticated', 'hello@happytails.org', extensions.crypt('pawhaven123', extensions.gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"name":"Happy Tails Rescue","city":"Austin, TX","account_type":"shelter"}'::jsonb, '2024-05-24T10:00:00.000Z', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
values ('b670e192-ba46-5e62-ab3a-d4b90cd9c6da', 'b670e192-ba46-5e62-ab3a-d4b90cd9c6da', 'b670e192-ba46-5e62-ab3a-d4b90cd9c6da', 'email', '{"sub":"b670e192-ba46-5e62-ab3a-d4b90cd9c6da","email":"hello@happytails.org","email_verified":true}'::jsonb, now(), now(), now())
on conflict do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token, email_change, email_change_token_new)
values ('00000000-0000-0000-0000-000000000000', '54aeda05-f642-56e7-af25-a84e7c7cc6aa', 'authenticated', 'authenticated', 'team@littlepaws.org', extensions.crypt('pawhaven123', extensions.gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"name":"Little Paws Sanctuary","city":"Round Rock, TX","account_type":"shelter"}'::jsonb, '2024-12-10T10:00:00.000Z', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
values ('54aeda05-f642-56e7-af25-a84e7c7cc6aa', '54aeda05-f642-56e7-af25-a84e7c7cc6aa', '54aeda05-f642-56e7-af25-a84e7c7cc6aa', 'email', '{"sub":"54aeda05-f642-56e7-af25-a84e7c7cc6aa","email":"team@littlepaws.org","email_verified":true}'::jsonb, now(), now(), now())
on conflict do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token, email_change, email_change_token_new)
values ('00000000-0000-0000-0000-000000000000', 'd797f013-58f5-5bd9-ac53-e4e7cfa7db94', 'authenticated', 'authenticated', 'jordan@example.com', extensions.crypt('pawhaven123', extensions.gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"name":"Jordan Lee","city":"Austin, TX","account_type":"private"}'::jsonb, '2026-09-11T10:00:00.000Z', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
values ('d797f013-58f5-5bd9-ac53-e4e7cfa7db94', 'd797f013-58f5-5bd9-ac53-e4e7cfa7db94', 'd797f013-58f5-5bd9-ac53-e4e7cfa7db94', 'email', '{"sub":"d797f013-58f5-5bd9-ac53-e4e7cfa7db94","email":"jordan@example.com","email_verified":true}'::jsonb, now(), now(), now())
on conflict do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token, email_change, email_change_token_new)
values ('00000000-0000-0000-0000-000000000000', 'd48e48f8-95fc-56a6-a274-1cf7ddb75f1c', 'authenticated', 'authenticated', 'maria@example.com', extensions.crypt('pawhaven123', extensions.gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"name":"Maria Chen","city":"Cedar Park, TX","account_type":"private"}'::jsonb, '2026-08-22T10:00:00.000Z', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
values ('d48e48f8-95fc-56a6-a274-1cf7ddb75f1c', 'd48e48f8-95fc-56a6-a274-1cf7ddb75f1c', 'd48e48f8-95fc-56a6-a274-1cf7ddb75f1c', 'email', '{"sub":"d48e48f8-95fc-56a6-a274-1cf7ddb75f1c","email":"maria@example.com","email_verified":true}'::jsonb, now(), now(), now())
on conflict do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token, email_change, email_change_token_new)
values ('00000000-0000-0000-0000-000000000000', '91780c6e-f348-54f7-ac59-30bd119b6f6a', 'authenticated', 'authenticated', 'priya@example.com', extensions.crypt('pawhaven123', extensions.gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"name":"Priya Shah","city":"Pflugerville, TX","account_type":"private"}'::jsonb, '2026-10-11T10:00:00.000Z', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
values ('91780c6e-f348-54f7-ac59-30bd119b6f6a', '91780c6e-f348-54f7-ac59-30bd119b6f6a', '91780c6e-f348-54f7-ac59-30bd119b6f6a', 'email', '{"sub":"91780c6e-f348-54f7-ac59-30bd119b6f6a","email":"priya@example.com","email_verified":true}'::jsonb, now(), now(), now())
on conflict do nothing;

-- 2. Profile details (role, bio, phone) on top of what the trigger created.
update public.profiles set role = 'user', bio = 'Dog walker, cat lover, plant over-waterer.', email_verified = true, created_at = '2026-07-13T10:00:00.000Z' where id = '73a8c6cf-db84-5c59-a20e-1a61a99b2a58';
update public.profile_private set phone = '(512) 555-0142', preferences = '{"emailNotifications":true,"messageNotifications":true,"showCity":true,"profileVisible":true}'::jsonb where id = '73a8c6cf-db84-5c59-a20e-1a61a99b2a58';
update public.profiles set role = 'admin', bio = null, email_verified = true, created_at = '2025-10-06T10:00:00.000Z' where id = 'dba9951e-36f8-5f54-ad01-875bd115c052';
update public.profile_private set phone = null, preferences = '{"emailNotifications":true,"messageNotifications":true,"showCity":true,"profileVisible":true}'::jsonb where id = 'dba9951e-36f8-5f54-ad01-875bd115c052';
update public.profiles set role = 'user', bio = null, email_verified = true, created_at = '2024-05-24T10:00:00.000Z' where id = 'b670e192-ba46-5e62-ab3a-d4b90cd9c6da';
update public.profile_private set phone = null, preferences = '{"emailNotifications":true,"messageNotifications":true,"showCity":true,"profileVisible":true}'::jsonb where id = 'b670e192-ba46-5e62-ab3a-d4b90cd9c6da';
update public.profiles set role = 'user', bio = null, email_verified = true, created_at = '2024-12-10T10:00:00.000Z' where id = '54aeda05-f642-56e7-af25-a84e7c7cc6aa';
update public.profile_private set phone = null, preferences = '{"emailNotifications":true,"messageNotifications":true,"showCity":true,"profileVisible":true}'::jsonb where id = '54aeda05-f642-56e7-af25-a84e7c7cc6aa';
update public.profiles set role = 'user', bio = null, email_verified = true, created_at = '2026-09-11T10:00:00.000Z' where id = 'd797f013-58f5-5bd9-ac53-e4e7cfa7db94';
update public.profile_private set phone = null, preferences = '{"emailNotifications":true,"messageNotifications":true,"showCity":true,"profileVisible":true}'::jsonb where id = 'd797f013-58f5-5bd9-ac53-e4e7cfa7db94';
update public.profiles set role = 'user', bio = null, email_verified = true, created_at = '2026-08-22T10:00:00.000Z' where id = 'd48e48f8-95fc-56a6-a274-1cf7ddb75f1c';
update public.profile_private set phone = null, preferences = '{"emailNotifications":true,"messageNotifications":true,"showCity":true,"profileVisible":true}'::jsonb where id = 'd48e48f8-95fc-56a6-a274-1cf7ddb75f1c';
update public.profiles set role = 'user', bio = null, email_verified = true, created_at = '2026-10-11T10:00:00.000Z' where id = '91780c6e-f348-54f7-ac59-30bd119b6f6a';
update public.profile_private set phone = null, preferences = '{"emailNotifications":true,"messageNotifications":true,"showCity":true,"profileVisible":true}'::jsonb where id = '91780c6e-f348-54f7-ac59-30bd119b6f6a';

-- 3. Pet listings
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('d3d55295-9020-584b-a02f-f38d3b23f111', 'b670e192-ba46-5e62-ab3a-d4b90cd9c6da', 'Luna', 'dog', 'Golden retriever', 24, 'female', 'large', 'Golden', 'Austin, TX', 3, 'adoption', 150, 'active', 'green', '{"vaccinated":true,"spayedNeutered":true,"microchipped":true,"dewormed":true,"specialNeeds":false,"notes":""}'::jsonb, null, array['Gentle', 'Playful', 'Loves walks']::text[], array['kids', 'dogs', 'first-time owners']::text[], 'Luna came to us after her family moved overseas. She is a gentle soul who loves long walks, belly rubs and greeting everyone at the door. She knows sit, stay and paw, and she is still working on not stealing socks.', null, array[]::text[], 214, null, '2026-11-07T10:00:00.000Z', '2026-11-07T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('c61be2c4-8701-5a89-a23a-a30423b73c0a', 'd797f013-58f5-5bd9-ac53-e4e7cfa7db94', 'Milo', 'cat', 'Domestic shorthair', 12, 'male', 'small', 'Orange tabby', 'Austin, TX', 5, 'rehoming', 50, 'active', 'peach', '{"vaccinated":true,"spayedNeutered":true,"microchipped":false,"dewormed":true,"specialNeeds":false,"notes":""}'::jsonb, null, array['Curious', 'Affectionate', 'Chatty']::text[], array['kids', 'cats']::text[], 'Milo is a curious orange tabby who will supervise everything you do. He sleeps at the foot of the bed and chirps when he wants attention.', 'A new family member has a severe cat allergy.', array[]::text[], 96, null, '2026-11-05T10:00:00.000Z', '2026-11-05T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('a272d0b6-3be1-57b7-a274-ceaf35e6fac6', '54aeda05-f642-56e7-af25-a84e7c7cc6aa', 'Willow', 'small', 'Holland lop rabbit', 8, 'female', 'small', 'Cream', 'Round Rock, TX', 12, 'adoption', 75, 'active', 'lilac', '{"vaccinated":true,"spayedNeutered":true,"microchipped":false,"dewormed":true,"specialNeeds":false,"notes":""}'::jsonb, null, array['Calm', 'Gentle']::text[], array['kids', 'first-time owners']::text[], 'Willow is a soft, calm bunny who loves fresh greens and quiet afternoons. She is litter trained and enjoys gentle pets once she knows you.', null, array[]::text[], 71, null, '2026-11-02T10:00:00.000Z', '2026-11-02T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('1fd394c2-893c-585a-ab66-d00ba9690274', 'd48e48f8-95fc-56a6-a274-1cf7ddb75f1c', 'Teddy', 'dog', 'Cavalier spaniel', 36, 'male', 'small', 'Blenheim', 'Cedar Park, TX', 16, 'rehoming', 100, 'active', 'sage', '{"vaccinated":true,"spayedNeutered":true,"microchipped":true,"dewormed":true,"specialNeeds":false,"notes":""}'::jsonb, null, array['Cuddly', 'Easygoing']::text[], array['kids', 'dogs', 'cats', 'first-time owners']::text[], 'Teddy is the definition of a lap dog. He is house trained, great on a leash and gets along with everyone he meets.', 'I''m relocating for work to an apartment that doesn''t allow dogs.', array[]::text[], 158, null, '2026-11-08T10:00:00.000Z', '2026-11-08T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('fadf7c01-ee56-5010-a90d-871dcf6b2615', 'b670e192-ba46-5e62-ab3a-d4b90cd9c6da', 'Pepper', 'cat', 'Tuxedo', 48, 'female', 'medium', 'Black & white', 'Austin, TX', 4, 'adoption', 85, 'active', 'green', '{"vaccinated":true,"spayedNeutered":true,"microchipped":true,"dewormed":true,"specialNeeds":false,"notes":""}'::jsonb, null, array['Independent', 'Calm']::text[], array['first-time owners']::text[], 'Pepper is a dignified lady who enjoys sunny windowsills and a good chin scratch on her own terms.', null, array[]::text[], 64, null, '2026-10-31T10:00:00.000Z', '2026-10-31T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('977ddcc7-7e99-5bfb-a8d2-aab8b1eb64d8', 'b670e192-ba46-5e62-ab3a-d4b90cd9c6da', 'Biscuit', 'dog', 'Beagle mix', 18, 'male', 'medium', 'Tricolor', 'Pflugerville, TX', 9, 'adoption', 120, 'active', 'peach', '{"vaccinated":true,"spayedNeutered":true,"microchipped":true,"dewormed":true,"specialNeeds":false,"notes":""}'::jsonb, null, array['Energetic', 'Friendly', 'Food motivated']::text[], array['kids', 'dogs']::text[], 'Biscuit has a nose for adventure and a heart full of love. He would thrive with an active family and a fenced yard.', null, array[]::text[], 120, null, '2026-11-04T10:00:00.000Z', '2026-11-04T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('c68aa84b-4cc0-5197-a868-de3d9622a33d', '91780c6e-f348-54f7-ac59-30bd119b6f6a', 'Kiwi', 'bird', 'Budgerigar', 14, 'male', 'small', 'Green & yellow', 'Austin, TX', 7, 'rehoming', 30, 'active', 'lilac', '{"vaccinated":false,"spayedNeutered":false,"microchipped":false,"dewormed":true,"specialNeeds":false,"notes":""}'::jsonb, null, array['Chatty', 'Social']::text[], array['kids']::text[], 'Kiwi whistles the first few notes of every song he hears. Comes with his cage and toys.', 'Our work schedules changed and he needs more company.', array[]::text[], 38, null, '2026-10-29T10:00:00.000Z', '2026-10-29T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('742a0ed9-b7ec-5f45-a85c-8173772eaedf', '54aeda05-f642-56e7-af25-a84e7c7cc6aa', 'Mochi', 'cat', 'Ragdoll', 6, 'female', 'small', 'Seal point', 'Round Rock, TX', 13, 'adoption', 140, 'active', 'sage', '{"vaccinated":true,"spayedNeutered":false,"microchipped":true,"dewormed":true,"specialNeeds":false,"notes":""}'::jsonb, null, array['Playful', 'Affectionate']::text[], array['kids', 'cats', 'first-time owners']::text[], 'Mochi is a fluffy kitten who goes limp the moment you pick her up. She loves feather toys and chasing her own tail.', null, array[]::text[], 189, null, '2026-11-09T10:00:00.000Z', '2026-11-09T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('08c70d97-3d4f-5a3e-a105-dd95d58be8dc', '54aeda05-f642-56e7-af25-a84e7c7cc6aa', 'Hazel', 'small', 'Guinea pig', 20, 'female', 'small', 'Brown & white', 'Austin, TX', 2, 'adoption', 25, 'active', 'peach', '{"vaccinated":true,"spayedNeutered":false,"microchipped":false,"dewormed":true,"specialNeeds":false,"notes":""}'::jsonb, null, array['Vocal', 'Gentle']::text[], array['kids', 'first-time owners']::text[], 'Hazel wheeks with joy at the sound of a crinkling bag. She is bonded with her sister Clover — ask us about adopting them together.', null, array[]::text[], 22, null, '2026-10-26T10:00:00.000Z', '2026-10-26T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('952f42c8-c640-5de7-a8dc-6c37ce436ecb', 'd797f013-58f5-5bd9-ac53-e4e7cfa7db94', 'Rocco', 'dog', 'Boxer', 60, 'male', 'large', 'Fawn', 'Georgetown, TX', 25, 'rehoming', 0, 'active', 'green', '{"vaccinated":true,"spayedNeutered":true,"microchipped":true,"dewormed":true,"specialNeeds":true,"notes":"Mild hip dysplasia, managed with daily supplements."}'::jsonb, null, array['Loyal', 'Goofy']::text[], array['dogs']::text[], 'Rocco is a goofy gentleman who thinks he is a lap dog. He needs a home without stairs.', 'Moving abroad and can''t bring him along.', array[]::text[], 47, null, '2026-10-21T10:00:00.000Z', '2026-10-21T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('f7a7379c-2a61-5f47-a733-ab453fefae41', '73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'Nala', 'cat', 'Maine coon mix', 30, 'female', 'medium', 'Brown tabby', 'Austin, TX', 0, 'rehoming', 60, 'active', 'peach', '{"vaccinated":true,"spayedNeutered":true,"microchipped":true,"dewormed":true,"specialNeeds":false,"notes":""}'::jsonb, null, array['Gentle', 'Quiet']::text[], array['cats', 'first-time owners']::text[], 'Nala is a gentle giant with a big fluffy tail. She enjoys quiet evenings and brushing sessions.', 'My new lease doesn''t allow pets.', array[]::text[], 83, null, '2026-11-06T10:00:00.000Z', '2026-11-06T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('8c3867fe-71ec-52a9-ad3f-c08598654f0b', '73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'Scout', 'dog', 'Border collie', 10, 'male', 'medium', 'Black & white', 'Austin, TX', 0, 'rehoming', 90, 'pending_review', 'green', '{"vaccinated":true,"spayedNeutered":false,"microchipped":true,"dewormed":true,"specialNeeds":false,"notes":""}'::jsonb, null, array['Smart', 'Energetic']::text[], array['kids', 'dogs']::text[], 'Scout is a whip-smart pup who already knows a dozen tricks and needs an active family.', 'He needs more space and exercise than I can give.', array[]::text[], 0, null, '2026-11-09T10:00:00.000Z', '2026-11-09T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('71eb1f1e-51ff-5d71-a32b-15d97f4bd7db', '73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'Olive', 'small', 'Netherland dwarf rabbit', 16, 'female', 'small', 'Gray', 'Austin, TX', 0, 'rehoming', 40, 'adopted', 'lilac', '{"vaccinated":true,"spayedNeutered":true,"microchipped":false,"dewormed":true,"specialNeeds":false,"notes":""}'::jsonb, null, array['Shy', 'Sweet']::text[], array['first-time owners']::text[], 'Olive is a shy little bun who blossoms with patience.', null, array[]::text[], 132, null, '2026-10-01T10:00:00.000Z', '2026-10-01T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.pets (id, owner_id, name, species, breed, age_months, sex, size, color, city, distance_miles, listing_type, fee, status, tone, health, details, temperament, good_with, story, reason_for_rehoming, photos, views, moderation_note, created_at, updated_at)
values ('cbd0f960-c9bf-5da8-a6de-36f846cc18f4', '91780c6e-f348-54f7-ac59-30bd119b6f6a', 'Puppies', 'dog', 'French bulldog', 2, 'male', 'small', 'Brindle', 'Houston, TX', 160, 'rehoming', 2500, 'pending_review', 'sage', '{"vaccinated":false,"spayedNeutered":false,"microchipped":false,"dewormed":true,"specialNeeds":false,"notes":""}'::jsonb, null, array[]::text[], array[]::text[], 'Several puppies available, deposit required to hold.', null, array[]::text[], 0, null, '2026-11-10T10:00:00.000Z', '2026-11-10T10:00:00.000Z')
on conflict (id) do nothing;

-- 4. Adoption applications
insert into public.applications (id, pet_id, applicant_id, status, answers, created_at, updated_at)
values ('21796948-f554-5c00-a78e-16cb7f27cebc', 'd3d55295-9020-584b-a02f-f38d3b23f111', '73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'in_review', '{"fullName":"Alex Rivera","email":"demo@pawhaven.app","phone":"(512) 555-0142","city":"Austin, TX","homeType":"House","hasYard":true,"otherPets":"One senior cat","kids":"None","experience":"Grew up with retrievers.","hoursAlone":"Under 4 hours","message":"Luna looks like the sweetest girl. We have a fenced yard and a lot of love to give."}'::jsonb, '2026-11-08T10:00:00.000Z', '2026-11-09T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.applications (id, pet_id, applicant_id, status, answers, created_at, updated_at)
values ('ccb956d6-68a2-5ade-a374-b71233ce0f27', '742a0ed9-b7ec-5f45-a85c-8173772eaedf', '73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'meet_greet', '{"fullName":"Alex Rivera","email":"demo@pawhaven.app","phone":"(512) 555-0142","city":"Austin, TX","homeType":"House","hasYard":true,"otherPets":"One senior cat","kids":"None","experience":"Two cats over 10 years.","hoursAlone":"Under 4 hours","message":"Would love to meet Mochi this weekend."}'::jsonb, '2026-11-09T10:00:00.000Z', '2026-11-10T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.applications (id, pet_id, applicant_id, status, answers, created_at, updated_at)
values ('32b51cf1-3f21-584d-a5f1-6ea5bde21a4c', 'f7a7379c-2a61-5f47-a733-ab453fefae41', 'd48e48f8-95fc-56a6-a274-1cf7ddb75f1c', 'submitted', '{"fullName":"Maria Chen","email":"maria@example.com","phone":"(512) 555-0199","city":"Cedar Park, TX","homeType":"House","hasYard":true,"otherPets":"None","kids":"Two (8 and 11)","experience":"Had cats growing up.","hoursAlone":"4–8 hours","message":"My kids have been asking for a fluffy cat — Nala seems perfect."}'::jsonb, '2026-11-08T10:00:00.000Z', '2026-11-08T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.applications (id, pet_id, applicant_id, status, answers, created_at, updated_at)
values ('c4630018-3f3f-542c-abed-892e34bbd5a9', 'f7a7379c-2a61-5f47-a733-ab453fefae41', '91780c6e-f348-54f7-ac59-30bd119b6f6a', 'in_review', '{"fullName":"Priya Shah","email":"priya@example.com","phone":"(512) 555-0110","city":"Pflugerville, TX","homeType":"Apartment","hasYard":false,"otherPets":"One indoor cat","kids":"None","experience":"Volunteer at a cat cafe.","hoursAlone":"Under 4 hours","message":"I work from home and would love a calm companion for my cat."}'::jsonb, '2026-11-07T10:00:00.000Z', '2026-11-09T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.applications (id, pet_id, applicant_id, status, answers, created_at, updated_at)
values ('a8607fb8-f83d-5160-a1fe-e8a77d7dba68', 'f7a7379c-2a61-5f47-a733-ab453fefae41', 'd797f013-58f5-5bd9-ac53-e4e7cfa7db94', 'declined', '{"fullName":"Jordan Lee","email":"jordan@example.com","phone":"(512) 555-0177","city":"Austin, TX","homeType":"Apartment","hasYard":false,"otherPets":"Two dogs","kids":"None","experience":"Some","hoursAlone":"8+ hours","message":"Interested!"}'::jsonb, '2026-11-06T10:00:00.000Z', '2026-11-07T10:00:00.000Z')
on conflict (id) do nothing;

-- 5. Conversations + messages
insert into public.conversations (id, pet_id, participant_ids, last_read_at)
values ('16fef052-016e-5bf0-a4e1-1a7936340f13', 'd3d55295-9020-584b-a02f-f38d3b23f111', array['73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'b670e192-ba46-5e62-ab3a-d4b90cd9c6da']::uuid[], '{"73a8c6cf-db84-5c59-a20e-1a61a99b2a58":"2026-11-09T10:00:00.000Z"}'::jsonb)
on conflict (id) do nothing;
insert into public.messages (id, conversation_id, from_id, text, at) values ('643ab483-7059-5055-aa2d-f169738dab44', '16fef052-016e-5bf0-a4e1-1a7936340f13', '73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'Hi! I just applied for Luna. Is she okay with cats?', '2026-11-08T10:00:00.000Z') on conflict (id) do nothing;
insert into public.messages (id, conversation_id, from_id, text, at) values ('b41022ac-aeb2-59da-ae92-274215b9b4ba', '16fef052-016e-5bf0-a4e1-1a7936340f13', 'b670e192-ba46-5e62-ab3a-d4b90cd9c6da', 'Hi Alex! Luna has lived with a calm cat before and did great. Would you like to set up a meet-and-greet?', '2026-11-08T22:00:00.000Z') on conflict (id) do nothing;
insert into public.messages (id, conversation_id, from_id, text, at) values ('840dafc5-b6ff-5e3d-a930-4d0a31090efc', '16fef052-016e-5bf0-a4e1-1a7936340f13', 'b670e192-ba46-5e62-ab3a-d4b90cd9c6da', 'We have openings Saturday at 10am or 2pm at our Austin location.', '2026-11-09T22:00:00.000Z') on conflict (id) do nothing;
insert into public.conversations (id, pet_id, participant_ids, last_read_at)
values ('27a2f0c9-ac21-5ac8-a086-b4f7a756a73d', 'f7a7379c-2a61-5f47-a733-ab453fefae41', array['73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'd48e48f8-95fc-56a6-a274-1cf7ddb75f1c']::uuid[], '{"73a8c6cf-db84-5c59-a20e-1a61a99b2a58":"2026-11-10T10:00:00.000Z"}'::jsonb)
on conflict (id) do nothing;
insert into public.messages (id, conversation_id, from_id, text, at) values ('34dfb4f1-bbed-50fd-a603-d5d5fa4929ec', '27a2f0c9-ac21-5ac8-a086-b4f7a756a73d', 'd48e48f8-95fc-56a6-a274-1cf7ddb75f1c', 'Hello! Does Nala get along with kids?', '2026-11-08T10:00:00.000Z') on conflict (id) do nothing;
insert into public.messages (id, conversation_id, from_id, text, at) values ('5baf89bc-803b-517d-a275-41b09f9f5073', '27a2f0c9-ac21-5ac8-a086-b4f7a756a73d', '73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'She does — she''s very patient. Happy to arrange a visit.', '2026-11-08T14:48:00.000Z') on conflict (id) do nothing;
insert into public.conversations (id, pet_id, participant_ids, last_read_at)
values ('81a7144a-7c51-5826-ac53-26a1984d176d', '1fd394c2-893c-585a-ab66-d00ba9690274', array['73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'd48e48f8-95fc-56a6-a274-1cf7ddb75f1c']::uuid[], '{"73a8c6cf-db84-5c59-a20e-1a61a99b2a58":"2026-11-07T10:00:00.000Z"}'::jsonb)
on conflict (id) do nothing;
insert into public.messages (id, conversation_id, from_id, text, at) values ('8b8264cf-15bc-59fe-ac58-ff4842453a66', '81a7144a-7c51-5826-ac53-26a1984d176d', '73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'Is Teddy still available?', '2026-11-07T10:00:00.000Z') on conflict (id) do nothing;
insert into public.messages (id, conversation_id, from_id, text, at) values ('a7b87582-fb2a-5eee-a29b-b31920531f70', '81a7144a-7c51-5826-ac53-26a1984d176d', 'd48e48f8-95fc-56a6-a274-1cf7ddb75f1c', 'He is! He''d love to meet you.', '2026-11-10T05:12:00.000Z') on conflict (id) do nothing;

-- 6. Reports (moderation queue)
insert into public.reports (id, target_type, target_id, reporter_id, reason, details, status, created_at)
values ('20b92a53-b019-5098-a5b4-8bffb24f63f5', 'pet', 'cbd0f960-c9bf-5da8-a6de-36f846cc18f4', 'd48e48f8-95fc-56a6-a274-1cf7ddb75f1c', 'selling_for_profit', 'Multiple puppies, asking for a deposit before meeting.', 'open', '2026-11-10T02:48:00.000Z')
on conflict (id) do nothing;
insert into public.reports (id, target_type, target_id, reporter_id, reason, details, status, created_at)
values ('3db57a8f-3acd-513f-a6db-537f0d80493a', 'pet', '952f42c8-c640-5de7-a8dc-6c37ce436ecb', '91780c6e-f348-54f7-ac59-30bd119b6f6a', 'other', 'Location seems far from the listed area.', 'open', '2026-11-09T10:00:00.000Z')
on conflict (id) do nothing;
insert into public.reports (id, target_type, target_id, reporter_id, reason, details, status, created_at)
values ('8512a008-e425-5373-ab32-c0d1fa9e4020', 'user', 'd797f013-58f5-5bd9-ac53-e4e7cfa7db94', 'd48e48f8-95fc-56a6-a274-1cf7ddb75f1c', 'inappropriate', 'Rude message.', 'dismissed', '2026-11-04T10:00:00.000Z')
on conflict (id) do nothing;

-- 7. Saved pets
insert into public.saved_pets (user_id, pet_id) values ('73a8c6cf-db84-5c59-a20e-1a61a99b2a58', '1fd394c2-893c-585a-ab66-d00ba9690274') on conflict do nothing;
insert into public.saved_pets (user_id, pet_id) values ('73a8c6cf-db84-5c59-a20e-1a61a99b2a58', 'a272d0b6-3be1-57b7-a274-ceaf35e6fac6') on conflict do nothing;
insert into public.saved_pets (user_id, pet_id) values ('73a8c6cf-db84-5c59-a20e-1a61a99b2a58', '977ddcc7-7e99-5bfb-a8d2-aab8b1eb64d8') on conflict do nothing;

commit;
