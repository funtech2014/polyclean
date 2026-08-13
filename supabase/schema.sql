-- PolyClean — Supabase schema, RLS policies, and RPC functions
-- Run this once in the Supabase SQL editor (Dashboard → SQL Editor → New query).
-- Column names are camelCase and double-quoted throughout so they match the
-- Dart models' toMap()/fromMap() keys exactly — no Dart-side renaming needed.

-- ============================================================================
-- 1. TABLES
-- ============================================================================

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  "fullName" text not null default '',
  email text not null default '',
  phone text not null default '',
  "matricOrStaffId" text not null default '',
  department text,
  role text not null default 'user',
  "photoUrl" text,
  gender text,
  "isActive" boolean not null default true,
  "fcmToken" text,
  -- Nullable (not NOT NULL): the app always sends this key explicitly, even
  -- when unset, and Postgres only applies a column DEFAULT when a key is
  -- omitted entirely — an explicit `null` still violates a NOT NULL
  -- constraint. append_fcm_token/remove_fcm_token/profiles_for_proximity
  -- all already treat a null array the same as an empty one.
  "fcmTokens" text[] default '{}',
  "lastSeenAt" timestamptz,
  "createdAt" timestamptz not null default now(),
  "updatedAt" timestamptz,
  "dailyRemindersOn" boolean not null default true,
  "lastRemindedOn" text,
  "backgroundLocationGranted" boolean not null default false,
  "lastLocationAccuracy" double precision,
  "lastLat" double precision,
  "lastLng" double precision,
  "lastLocationAt" timestamptz,
  "locationOptIn" boolean not null default false,
  "campusId" text,
  "campusSetManually" boolean not null default false
);

create table if not exists public.campuses (
  id text primary key,
  name text not null,
  "campusBufferMetres" double precision not null default 0,
  polygon jsonb not null default '[]',
  "isTest" boolean not null default false,
  "centreLat" double precision,
  "centreLng" double precision,
  "createdAt" timestamptz not null default now()
);

create table if not exists public.bins (
  id text primary key,
  name text not null,
  "locationName" text not null default '',
  latitude double precision not null,
  longitude double precision not null,
  zone text not null default '',
  capacity text not null default 'medium',
  "fillLevel" text not null default 'empty',
  status text not null default 'active',
  "lastEmptiedAt" timestamptz,
  "createdBy" text not null default '',
  "createdAt" timestamptz not null default now()
);

create table if not exists public.reports (
  id text primary key,
  "userId" uuid not null references public.profiles(id) on delete cascade,
  "reporterName" text not null default '',
  "reporterPhone" text not null default '',
  "reporterPhotoUrl" text,
  title text not null default '',
  description text not null default '',
  "imageUrl" text,
  latitude double precision,
  longitude double precision,
  "locationName" text not null default '',
  "binId" text references public.bins(id) on delete set null,
  status text not null default 'pending',
  priority text not null default 'low',
  "assignedTo" text,
  "adminNote" text,
  "createdAt" timestamptz not null default now(),
  "updatedAt" timestamptz,
  "resolvedAt" timestamptz,
  "reportType" text not null default 'litter'
);

create table if not exists public.schedules (
  id text primary key,
  zone text not null default '',
  "dayOfWeek" int not null default 1,
  "timeLabel" text not null default '',
  team text not null default 'Green Crew',
  note text,
  "isActive" boolean not null default true,
  "createdBy" text not null default '',
  "createdAt" timestamptz not null default now()
);

create table if not exists public.notifications (
  id text primary key,
  "userId" uuid not null references public.profiles(id) on delete cascade,
  title text not null default '',
  body text not null default '',
  type text not null default 'announcement',
  "relatedReportId" text,
  "isRead" boolean not null default false,
  "createdAt" timestamptz not null default now(),
  "skipPush" boolean not null default false
);

create index if not exists reports_user_id_idx on public.reports ("userId");
create index if not exists reports_bin_id_idx on public.reports ("binId");
create index if not exists reports_status_idx on public.reports (status);
create index if not exists notifications_user_id_created_idx on public.notifications ("userId", "createdAt" desc);

-- Realtime: the app's .stream() calls (bins list, campus map, reports,
-- notifications, schedules) need each table added to the supabase_realtime
-- publication — this doesn't happen automatically just by creating a table.
do $$
declare
  tbl text;
begin
  foreach tbl in array array['bins', 'campuses', 'reports', 'schedules', 'notifications'] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = tbl
    ) then
      execute format('alter publication supabase_realtime add table public.%I', tbl);
    end if;
  end loop;
end $$;

-- ============================================================================
-- 2. HELPER FUNCTIONS (security definer — bypass RLS deliberately, narrow surface)
-- ============================================================================

-- True if the calling user's profile row has role = 'admin'.
create or replace function public.is_admin()
returns boolean
language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

-- Returns just the ids of every profile with the given role. Used by the app
-- to fan notifications out to "all users" or "all admins" without granting
-- every signed-in user read access to everyone else's full profile.
create or replace function public.profile_ids_by_role(p_role text)
returns setof uuid
language sql stable security definer set search_path = public as $$
  select id from public.profiles where role = p_role;
$$;

-- Returns just the location fields needed for proximity notifications
-- (e.g. "a bin near you is full"), scoped to one role, without exposing PII.
create or replace function public.profiles_for_proximity(p_role text)
returns table(id uuid, "lastLat" double precision, "lastLng" double precision, "lastLocationAt" timestamptz)
language sql stable security definer set search_path = public as $$
  select id, "lastLat", "lastLng", "lastLocationAt" from public.profiles where role = p_role;
$$;

-- Atomically appends a token to fcmTokens if not already present (mirrors
-- Firestore's FieldValue.arrayUnion).
create or replace function public.append_fcm_token(p_user_id uuid, p_token text)
returns void
language sql security definer set search_path = public as $$
  update public.profiles
  set "fcmTokens" = array_append(coalesce("fcmTokens", '{}'::text[]), p_token)
  where id = p_user_id and not (p_token = any(coalesce("fcmTokens", '{}'::text[])));
$$;

-- Atomically removes a token from fcmTokens (mirrors FieldValue.arrayRemove).
create or replace function public.remove_fcm_token(p_user_id uuid, p_token text)
returns void
language sql security definer set search_path = public as $$
  update public.profiles
  set "fcmTokens" = array_remove("fcmTokens", p_token)
  where id = p_user_id;
$$;

-- Atomically claims "today's" reminder slot for a user; returns false if
-- another call already claimed it (mirrors the old Firestore transaction).
create or replace function public.try_mark_reminded(p_user_id uuid, p_date_key text)
returns boolean
language plpgsql security definer set search_path = public as $$
declare
  claimed boolean;
begin
  update public.profiles
  set "lastRemindedOn" = p_date_key
  where id = p_user_id and ("lastRemindedOn" is distinct from p_date_key)
  returning true into claimed;
  return coalesce(claimed, false);
end;
$$;

-- Seeds the default Ede campus geofence the first time the app ever boots,
-- when nobody may be signed in yet (RLS would otherwise block this insert).
-- Safe to call repeatedly — it only writes when campuses is empty.
create or replace function public.bootstrap_default_campus()
returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from public.campuses limit 1) then
    insert into public.campuses (id, name, "campusBufferMetres", polygon, "createdAt")
    values (
      'ede_main_campus',
      'Federal Polytechnic Ede (Main Campus)',
      100.0,
      '[{"latitude":7.747,"longitude":4.431},{"latitude":7.747,"longitude":4.451},{"latitude":7.727,"longitude":4.451},{"latitude":7.727,"longitude":4.431}]'::jsonb,
      now()
    );
  end if;
end;
$$;

-- ============================================================================
-- 3. ROW LEVEL SECURITY
-- ============================================================================

alter table public.profiles enable row level security;
alter table public.campuses enable row level security;
alter table public.bins enable row level security;
alter table public.reports enable row level security;
alter table public.schedules enable row level security;
alter table public.notifications enable row level security;

-- profiles: everyone can read/update their own row; admins can read/update/delete any row.
drop policy if exists "profiles_select_own_or_admin" on public.profiles;
create policy "profiles_select_own_or_admin" on public.profiles
  for select using (id = auth.uid() or public.is_admin());
drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own" on public.profiles
  for insert with check (id = auth.uid());
drop policy if exists "profiles_update_own_or_admin" on public.profiles;
create policy "profiles_update_own_or_admin" on public.profiles
  for update using (id = auth.uid() or public.is_admin());
drop policy if exists "profiles_delete_admin" on public.profiles;
create policy "profiles_delete_admin" on public.profiles
  for delete using (public.is_admin());

-- campuses: any signed-in user can read (needed for geofence checks);
-- only admins can write (bootstrap uses the security-definer RPC above,
-- which bypasses RLS, so the very first campus row doesn't need anyone
-- signed in yet).
drop policy if exists "campuses_select_authenticated" on public.campuses;
create policy "campuses_select_authenticated" on public.campuses
  for select using (auth.uid() is not null);
drop policy if exists "campuses_write_admin" on public.campuses;
create policy "campuses_write_admin" on public.campuses
  for all using (public.is_admin()) with check (public.is_admin());

-- bins: any signed-in user can read; only admins can write.
drop policy if exists "bins_select_authenticated" on public.bins;
create policy "bins_select_authenticated" on public.bins
  for select using (auth.uid() is not null);
drop policy if exists "bins_write_admin" on public.bins;
create policy "bins_write_admin" on public.bins
  for all using (public.is_admin()) with check (public.is_admin());

-- reports: users can read/insert their own reports; admins can read/update/delete any.
drop policy if exists "reports_select_own_or_admin" on public.reports;
create policy "reports_select_own_or_admin" on public.reports
  for select using ("userId" = auth.uid() or public.is_admin());
drop policy if exists "reports_insert_own" on public.reports;
create policy "reports_insert_own" on public.reports
  for insert with check ("userId" = auth.uid());
drop policy if exists "reports_update_admin" on public.reports;
create policy "reports_update_admin" on public.reports
  for update using (public.is_admin());
drop policy if exists "reports_delete_own_or_admin" on public.reports;
create policy "reports_delete_own_or_admin" on public.reports
  for delete using ("userId" = auth.uid() or public.is_admin());

-- schedules: any signed-in user can read; only admins can write.
drop policy if exists "schedules_select_authenticated" on public.schedules;
create policy "schedules_select_authenticated" on public.schedules
  for select using (auth.uid() is not null);
drop policy if exists "schedules_write_admin" on public.schedules;
create policy "schedules_write_admin" on public.schedules
  for all using (public.is_admin()) with check (public.is_admin());

-- notifications: a user can only ever read/update/delete their own rows.
-- INSERT is intentionally open to any signed-in user — the app's existing
-- broadcast/notifyAdmins/notifyUsersNearLocation/sendToUser flows all write
-- notifications addressed to *other* users as part of normal, legitimate
-- app behaviour (e.g. any user reporting a bin as full notifies admins).
drop policy if exists "notifications_select_own" on public.notifications;
create policy "notifications_select_own" on public.notifications
  for select using ("userId" = auth.uid());
drop policy if exists "notifications_insert_authenticated" on public.notifications;
create policy "notifications_insert_authenticated" on public.notifications
  for insert with check (auth.uid() is not null);
drop policy if exists "notifications_update_own" on public.notifications;
create policy "notifications_update_own" on public.notifications
  for update using ("userId" = auth.uid());
drop policy if exists "notifications_delete_own" on public.notifications;
create policy "notifications_delete_own" on public.notifications
  for delete using ("userId" = auth.uid());

-- ============================================================================
-- 4. STORAGE BUCKET
-- ============================================================================

insert into storage.buckets (id, name, public)
values ('polyclean', 'polyclean', true)
on conflict (id) do nothing;

drop policy if exists "polyclean_storage_read_public" on storage.objects;
create policy "polyclean_storage_read_public" on storage.objects
  for select using (bucket_id = 'polyclean');
drop policy if exists "polyclean_storage_write_authenticated" on storage.objects;
create policy "polyclean_storage_write_authenticated" on storage.objects
  for insert with check (bucket_id = 'polyclean' and auth.uid() is not null);
drop policy if exists "polyclean_storage_update_authenticated" on storage.objects;
create policy "polyclean_storage_update_authenticated" on storage.objects
  for update using (bucket_id = 'polyclean' and auth.uid() is not null);
drop policy if exists "polyclean_storage_delete_authenticated" on storage.objects;
create policy "polyclean_storage_delete_authenticated" on storage.objects
  for delete using (bucket_id = 'polyclean' and auth.uid() is not null);
