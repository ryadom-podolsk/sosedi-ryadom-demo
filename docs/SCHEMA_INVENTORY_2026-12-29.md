# Supabase schema inventory — 2026-12-29

> Reconstructed inventory from read-only catalog queries and Supabase table metadata. This is **not** an original migration history, a pg_dump archive, or a complete restorable SQL backup. Do not treat it as a substitute for one.

## Project

- Supabase project ref: `ncojmpqreannxvyvntnk`
- Region: `eu-central-1` (Frankfurt)
- Status at inspection: `ACTIVE_HEALTHY`
- Target branch for project work: `feature/supabase-backend`
- No changes were made to database objects during this inspection.

## Application tables

All six application tables were reported with RLS enabled and 0 rows at inspection time.

### `public.profiles`
- `user_id uuid` primary key; FK to `auth.users(id)`
- `display_name text`, length 1–60
- `avatar_url text`, nullable
- `created_at timestamptz default now()`
- `updated_at timestamptz default now()`

### `public.homes`
- `id uuid primary key default gen_random_uuid()`
- `title text`, length 2–120
- `city text`, length 1–100
- `address text`, length 3–200
- `created_by uuid`, FK to `auth.users(id)`
- `created_at timestamptz default now()`

### `public.home_memberships`
- `id uuid primary key default gen_random_uuid()`
- `home_id uuid`, FK to `public.homes(id)`
- `user_id uuid`, FK to `auth.users(id)`
- `role text default 'resident'`, allowed: resident, manager
- `status text default 'pending'`, allowed: pending, active, rejected
- `created_at timestamptz default now()`
- Unique pair: `(home_id, user_id)`

### `public.announcements`
- `id uuid primary key default gen_random_uuid()`
- `home_id uuid`, FK to `public.homes(id)`
- `author_id uuid`, FK to `auth.users(id)`
- `title text`, length 3–120
- `body text`, length 1–5000
- `category text default 'Общее'`
- `status text default 'published'`, allowed: published, hidden, closed
- `created_at timestamptz default now()`
- `updated_at timestamptz default now()`

### `public.announcement_comments`
- `id uuid primary key default gen_random_uuid()`
- `announcement_id uuid`, FK to `public.announcements(id)`
- `author_id uuid`, FK to `auth.users(id)`
- `body text`, length 1–2000
- `created_at timestamptz default now()`

### `public.home_messages`
- `id uuid primary key default gen_random_uuid()`
- `home_id uuid`, FK to `public.homes(id)`
- `author_id uuid`, FK to `auth.users(id)`
- `body text`, length 1–2000
- `created_at timestamptz default now()`

## Indexes observed

- Primary-key indexes on all six tables.
- `home_memberships(home_id, user_id)` unique.
- `home_memberships(home_id, status)`
- `home_memberships(user_id, status)`
- `announcements(home_id, created_at DESC)`
- `announcement_comments(announcement_id, created_at)`
- `home_messages(home_id, created_at DESC)`

## RLS policies observed

Policies below are for role `authenticated`; no anonymous application-table policy was observed.

- `profiles`: owner-only SELECT, INSERT and UPDATE.
- `homes`: authenticated users can discover homes (SELECT condition `true`); creator can INSERT and UPDATE their own home.
- `home_memberships`: user can request own pending resident membership; user sees own membership or same-home memberships if already active; home manager can UPDATE membership rows for their home.
- `announcements`: active home members can read published announcements plus their own/manager-visible rows; active members can INSERT as themselves; author or home manager can UPDATE/DELETE under the recorded checks.
- `announcement_comments`: active home members can read eligible comments; active members can comment on published announcements as themselves; author can delete own comment.
- `home_messages`: active home members can SELECT and INSERT messages as themselves.

## Private functions and triggers observed

Functions in schema `private`:

- `private.add_home_creator_as_manager()`: SECURITY DEFINER, empty search_path; after a home is inserted, verifies authenticated creator and inserts them as active manager.
- `private.is_active_home_member(target_home uuid)`: stable SECURITY DEFINER SQL function, empty search_path.
- `private.is_home_manager(target_home uuid)`: stable SECURITY DEFINER SQL function, empty search_path.
- `private.prevent_home_membership_identity_change()`: rejects changes to membership id, home_id, user_id, role and created_at.

Triggers:
- `public.homes`: AFTER INSERT invokes `private.add_home_creator_as_manager()`.
- `public.home_memberships`: BEFORE UPDATE invokes `private.prevent_home_membership_identity_change()`.

## Realtime publication

The `supabase_realtime` publication includes:
- `public.announcement_comments`
- `public.announcements`
- `public.home_memberships`
- `public.home_messages`

## Migration ledger

Supabase reports these migration versions and names:
- `20261228224125 initial_neighborhood_core`
- `20261228224135 secure_home_manager_membership`
- `20261229201013 tighten_public_table_grants`
- `20261229201033 add_home_chat_messages`
- `20261229201214 enable_home_realtime`
- `20261229202802 protect_home_membership_identity`
- `20261229203234 secure_postgres_public_default_privileges`

The migration ledger returns names/versions only; original SQL bodies were not available from that endpoint or in the inspected repository tree.

## Open items before a restorable migration package

1. Capture exact column-level grants, schema grants, default privileges, ownership, extensions and all constraint definitions.
2. Capture complete function ACLs and trigger definitions, including disabled/enabled state.
3. Resolve the known `supabase_admin` default-privileges limitation through a supported provider mechanism; do not attempt privilege escalation.
4. Review broad authenticated SELECT on `homes` and whether full addresses should be exposed before membership.
5. Restrict immutable columns and valid status transitions for tables other than the already protected membership identity fields.
6. Add/review indexes for foreign keys where appropriate.
7. Obtain an actual provider-supported schema/data export and test restore in a separate environment.
8. Plan Auth migration separately; this inventory does not include `auth.users`, password hashes, sessions, secrets or provider configuration.
9. Plan Storage buckets/files and Edge Functions separately; they are not covered by this inventory.
10. Before production, assess Russian personal-data localization and provider/legal requirements. Do not put real residents' personal data into the current Frankfurt test project.

## Current backup status

No full archive backup or verified restore package has been created. The application tables were empty at the time of inspection, but that does not make the current database fully backed up.