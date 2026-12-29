-- RECONSTRUCTED SCHEMA SNAPSHOT — 2026-12-29
-- Source: live Supabase catalog for project sosedi-ryadom (ncojmpqreannxvyvntnk).
-- WARNING: This is NOT an official pg_dump, NOT original migration history,
-- and has NOT been tested by restoring into a clean Supabase project.
-- Review provider-managed roles, auth schema, extensions, grants, and policies
-- before use. Do not execute blindly in production.
-- Application tables were observed empty at capture time.

begin;

create schema if not exists private;

create table if not exists public.homes (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  city text not null,
  address text not null,
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  constraint homes_title_check check (char_length(title) between 2 and 120),
  constraint homes_city_check check (char_length(city) between 1 and 100),
  constraint homes_address_check check (char_length(address) between 3 and 200)
);

create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_display_name_check check (char_length(display_name) between 1 and 60)
);

create table if not exists public.home_memberships (
  id uuid primary key default gen_random_uuid(),
  home_id uuid not null references public.homes(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'resident',
  status text not null default 'pending',
  created_at timestamptz not null default now(),
  constraint home_memberships_home_id_user_id_key unique (home_id,user_id),
  constraint home_memberships_role_check check (role = any (array['resident','manager'])),
  constraint home_memberships_status_check check (status = any (array['pending','active','rejected']))
);

create table if not exists public.announcements (
  id uuid primary key default gen_random_uuid(),
  home_id uuid not null references public.homes(id) on delete cascade,
  author_id uuid not null references auth.users(id) on delete restrict,
  title text not null,
  body text not null,
  category text not null default 'Общее',
  status text not null default 'published',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint announcements_title_check check (char_length(title) between 3 and 120),
  constraint announcements_body_check check (char_length(body) between 1 and 5000),
  constraint announcements_status_check check (status = any (array['published','hidden','closed']))
);

create table if not exists public.announcement_comments (
  id uuid primary key default gen_random_uuid(),
  announcement_id uuid not null references public.announcements(id) on delete cascade,
  author_id uuid not null references auth.users(id) on delete restrict,
  body text not null,
  created_at timestamptz not null default now(),
  constraint announcement_comments_body_check check (char_length(body) between 1 and 2000)
);

create table if not exists public.home_messages (
  id uuid primary key default gen_random_uuid(),
  home_id uuid not null references public.homes(id) on delete cascade,
  author_id uuid not null references auth.users(id) on delete cascade,
  body text not null,
  created_at timestamptz not null default now(),
  constraint home_messages_body_check check (char_length(body) between 1 and 2000)
);

create index if not exists comments_announcement_created_idx on public.announcement_comments (announcement_id,created_at);
create index if not exists announcements_home_created_idx on public.announcements (home_id,created_at desc);
create index if not exists home_memberships_home_status_idx on public.home_memberships (home_id,status);
create index if not exists home_memberships_user_status_idx on public.home_memberships (user_id,status);
create index if not exists home_messages_home_created_idx on public.home_messages (home_id,created_at desc);

create or replace function private.add_home_creator_as_manager()
returns trigger language plpgsql security definer set search_path to ''
as $function$
begin
  if (select auth.uid()) is null or new.created_by <> (select auth.uid()) then
    raise exception 'Home creator must be the authenticated user';
  end if;
  insert into public.home_memberships (home_id,user_id,role,status)
  values (new.id,new.created_by,'manager','active');
  return new;
end;
$function$;

create or replace function private.is_active_home_member(target_home uuid)
returns boolean language sql stable security definer set search_path to ''
as $function$
  select exists (
    select 1 from public.home_memberships m
    where m.home_id = target_home
      and m.user_id = (select auth.uid())
      and m.status = 'active'
  );
$function$;

create or replace function private.is_home_manager(target_home uuid)
returns boolean language sql stable security definer set search_path to ''
as $function$
  select exists (
    select 1 from public.home_memberships m
    where m.home_id = target_home
      and m.user_id = (select auth.uid())
      and m.status = 'active'
      and m.role = 'manager'
  );
$function$;

create or replace function private.prevent_home_membership_identity_change()
returns trigger language plpgsql set search_path to ''
as $function$
begin
  if new.id is distinct from old.id
     or new.home_id is distinct from old.home_id
     or new.user_id is distinct from old.user_id
     or new.role is distinct from old.role
     or new.created_at is distinct from old.created_at then
    raise exception 'Membership identity and role fields cannot be changed';
  end if;
  return new;
end;
$function$;

drop trigger if exists home_creator_membership_after_insert on public.homes;
create trigger home_creator_membership_after_insert
after insert on public.homes for each row
execute function private.add_home_creator_as_manager();

drop trigger if exists prevent_home_membership_identity_change on public.home_memberships;
create trigger prevent_home_membership_identity_change
before update on public.home_memberships for each row
execute function private.prevent_home_membership_identity_change();

alter table public.homes enable row level security;
alter table public.profiles enable row level security;
alter table public.home_memberships enable row level security;
alter table public.announcements enable row level security;
alter table public.announcement_comments enable row level security;
alter table public.home_messages enable row level security;

-- RLS policies reconstructed from pg_policies.
drop policy if exists "authenticated users can discover homes" on public.homes;
create policy "authenticated users can discover homes" on public.homes for select to authenticated using (true);
drop policy if exists "user creates home" on public.homes;
create policy "user creates home" on public.homes for insert to authenticated with check ((select auth.uid()) = created_by);
drop policy if exists "home creator updates home" on public.homes;
create policy "home creator updates home" on public.homes for update to authenticated using ((select auth.uid()) = created_by) with check ((select auth.uid()) = created_by);

drop policy if exists "profile owner reads own profile" on public.profiles;
create policy "profile owner reads own profile" on public.profiles for select to authenticated using ((select auth.uid()) = user_id);
drop policy if exists "profile owner creates own profile" on public.profiles;
create policy "profile owner creates own profile" on public.profiles for insert to authenticated with check ((select auth.uid()) = user_id);
drop policy if exists "profile owner updates own profile" on public.profiles;
create policy "profile owner updates own profile" on public.profiles for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

drop policy if exists "member sees own or same-home membership" on public.home_memberships;
create policy "member sees own or same-home membership" on public.home_memberships for select to authenticated using (user_id = (select auth.uid()) or private.is_active_home_member(home_id));
drop policy if exists "user requests membership" on public.home_memberships;
create policy "user requests membership" on public.home_memberships for insert to authenticated with check (user_id = (select auth.uid()) and status = 'pending' and role = 'resident');
drop policy if exists "home manager reviews membership" on public.home_memberships;
create policy "home manager reviews membership" on public.home_memberships for update to authenticated using (private.is_home_manager(home_id)) with check (private.is_home_manager(home_id));

drop policy if exists "home members read announcements" on public.announcements;
create policy "home members read announcements" on public.announcements for select to authenticated using (private.is_active_home_member(home_id) and (status = 'published' or author_id = (select auth.uid()) or private.is_home_manager(home_id)));
drop policy if exists "active members publish announcements" on public.announcements;
create policy "active members publish announcements" on public.announcements for insert to authenticated with check (author_id = (select auth.uid()) and private.is_active_home_member(home_id));
drop policy if exists "author or manager updates announcements" on public.announcements;
create policy "author or manager updates announcements" on public.announcements for update to authenticated using (author_id = (select auth.uid()) or private.is_home_manager(home_id)) with check (private.is_active_home_member(home_id) and (author_id = (select auth.uid()) or private.is_home_manager(home_id)));
drop policy if exists "author or manager deletes announcements" on public.announcements;
create policy "author or manager deletes announcements" on public.announcements for delete to authenticated using (author_id = (select auth.uid()) or private.is_home_manager(home_id));

drop policy if exists "home members read comments" on public.announcement_comments;
create policy "home members read comments" on public.announcement_comments for select to authenticated using (exists (select 1 from public.announcements a where a.id = announcement_comments.announcement_id and private.is_active_home_member(a.home_id) and (a.status = 'published' or a.author_id = (select auth.uid()) or private.is_home_manager(a.home_id))));
drop policy if exists "home members add comments" on public.announcement_comments;
create policy "home members add comments" on public.announcement_comments for insert to authenticated with check (author_id = (select auth.uid()) and exists (select 1 from public.announcements a where a.id = announcement_comments.announcement_id and a.status = 'published' and private.is_active_home_member(a.home_id)));
drop policy if exists "comment author deletes own comment" on public.announcement_comments;
create policy "comment author deletes own comment" on public.announcement_comments for delete to authenticated using (author_id = (select auth.uid()));

drop policy if exists "active home members read messages" on public.home_messages;
create policy "active home members read messages" on public.home_messages for select to authenticated using (private.is_active_home_member(home_id));
drop policy if exists "active home members send messages" on public.home_messages;
create policy "active home members send messages" on public.home_messages for insert to authenticated with check (author_id = (select auth.uid()) and private.is_active_home_member(home_id));

-- Current observed application grants (service_role is provider-managed).
revoke all on all tables in schema public from anon;
grant select,insert,update,delete on public.profiles,public.homes,public.home_memberships,public.announcements,public.announcement_comments to authenticated;
grant select,insert on public.home_messages to authenticated;

-- Private function execution ACLs observed at capture time.
revoke all on function private.add_home_creator_as_manager() from public,anon,authenticated;
grant execute on function private.add_home_creator_as_manager() to postgres;
revoke all on function private.prevent_home_membership_identity_change() from public,anon,authenticated;
grant execute on function private.prevent_home_membership_identity_change() to postgres;
revoke all on function private.is_active_home_member(uuid) from public,anon;
grant execute on function private.is_active_home_member(uuid) to authenticated;
revoke all on function private.is_home_manager(uuid) from public,anon;
grant execute on function private.is_home_manager(uuid) to authenticated;

-- Realtime publication membership (idempotent additions).
do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='home_messages') then
    alter publication supabase_realtime add table public.home_messages;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='announcements') then
    alter publication supabase_realtime add table public.announcements;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='announcement_comments') then
    alter publication supabase_realtime add table public.announcement_comments;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='home_memberships') then
    alter publication supabase_realtime add table public.home_memberships;
  end if;
end $$;

commit;

-- KNOWN LIMITATIONS / MUST REVIEW BEFORE RESTORE:
-- 1. This file is reconstructed, not a provider-generated full schema dump.
-- 2. Existing FK constraints, exact table ACLs/default ACLs, schema ACLs, extensions,
--    storage/auth configuration, auth users, secrets, and provider-managed objects
--    are not fully recreated here.
-- 3. homes SELECT is currently broad for authenticated users; review address exposure.
-- 4. UPDATE table grants allow edits to technical columns on several tables;
--    RLS does not itself protect individual columns.
-- 5. Membership status transitions are not constrained beyond the CHECK list.
-- 6. Four foreign keys were reported without supporting indexes by the advisor.
-- 7. Validate every policy/function/trigger against live source and restore into
--    a disposable target before any production migration.
