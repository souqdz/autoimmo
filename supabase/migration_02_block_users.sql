-- =====================================================================
-- Migration à exécuter UNE FOIS : blocage d'utilisateurs
-- (à lancer après migration_01_reports_and_account_deletion.sql)
-- =====================================================================

create table if not exists public.blocked_users (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

alter table public.blocked_users enable row level security;

drop policy if exists "blocked_select_own" on public.blocked_users;
drop policy if exists "blocked_insert_own" on public.blocked_users;
drop policy if exists "blocked_delete_own" on public.blocked_users;

create policy "blocked_select_own" on public.blocked_users
  for select to authenticated using (auth.uid() = blocker_id);
create policy "blocked_insert_own" on public.blocked_users
  for insert to authenticated with check (auth.uid() = blocker_id);
create policy "blocked_delete_own" on public.blocked_users
  for delete to authenticated using (auth.uid() = blocker_id);

-- Les annonces d'un vendeur bloqué disparaissent pour celui qui l'a bloqué.
drop policy if exists "listings_select" on public.listings;
create policy "listings_select" on public.listings
  for select using (
    auth.uid() = user_id
    or (
      status = 'active'
      and not exists (
        select 1 from public.blocked_users b
        where b.blocker_id = auth.uid() and b.blocked_id = listings.user_id
      )
    )
  );
