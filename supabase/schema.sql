-- =====================================================================
-- AutoImmo : schéma Supabase (à exécuter dans SQL Editor, en une fois)
-- =====================================================================

-- ---------- Profils (1 ligne par utilisateur) ----------
create table public.profiles (
  id           uuid primary key references auth.users(id) on delete cascade,
  full_name    text,
  phone        text,
  account_type text not null default 'individual'
               check (account_type in ('individual', 'agency')),
  verified     boolean not null default false,
  created_at   timestamptz not null default now()
);

-- Création automatique du profil à l'inscription
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into public.profiles (id, full_name)
  values (new.id, new.raw_user_meta_data ->> 'full_name');
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- Annonces ----------
create table public.listings (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles(id) on delete cascade,
  category    text not null check (category in ('car', 'real_estate')),
  title       text not null check (char_length(title) between 8 and 80),
  description text,
  price       numeric not null check (price > 0),
  negotiable  boolean not null default false,
  wilaya_id   int not null check (wilaya_id between 1 and 58),
  commune     text,
  phone       text,
  details     jsonb not null default '{}'::jsonb,  -- champs spécifiques voiture / immobilier
  images      text[] not null default '{}',
  status      text not null default 'active'
              check (status in ('pending', 'active', 'sold', 'rejected')),
  views_count int not null default 0,
  created_at  timestamptz not null default now()
);

create index listings_feed_idx   on public.listings (status, category, wilaya_id, created_at desc);
create index listings_details_gin on public.listings using gin (details);
create index listings_user_idx   on public.listings (user_id);

-- ---------- Favoris ----------
create table public.favorites (
  user_id    uuid not null references public.profiles(id) on delete cascade,
  listing_id uuid not null references public.listings(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, listing_id)
);

-- ---------- Signalements ----------
create table public.reports (
  id          uuid primary key default gen_random_uuid(),
  listing_id  uuid not null references public.listings(id) on delete cascade,
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  reason      text not null
              check (reason in ('spam', 'fake', 'wrong_category', 'prohibited', 'sold', 'other')),
  details     text check (char_length(details) <= 500),
  created_at  timestamptz not null default now(),
  unique (listing_id, reporter_id)   -- un seul signalement par utilisateur et par annonce
);

-- ---------- Utilisateurs bloqués ----------
create table public.blocked_users (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

-- =====================================================================
-- Row Level Security : indispensable, la clé "anon" est publique
-- =====================================================================
alter table public.profiles  enable row level security;
alter table public.listings  enable row level security;
alter table public.favorites enable row level security;
alter table public.reports   enable row level security;
alter table public.blocked_users enable row level security;

-- Profils : lecture publique limitée aux champs non sensibles.
-- Le numéro de téléphone du profil ne doit pas être exposé via l'API.
create policy "profiles_select_all" on public.profiles
  for select using (true);

revoke select on public.profiles from anon, authenticated;
grant select (id, full_name, account_type, verified, created_at)
  on public.profiles to anon, authenticated;

create policy "profiles_update_own" on public.profiles
  for update to authenticated
  using (auth.uid() = id) with check (auth.uid() = id);

-- Un utilisateur ne peut modifier QUE ces colonnes (pas "verified" ni "account_type")
revoke update on public.profiles from authenticated;
grant  update (full_name, phone) on public.profiles to authenticated;

-- Annonces
-- Les annonces d'un vendeur bloqué disparaissent pour celui qui l'a bloqué.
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

-- MODÉRATION : pour valider les annonces avant publication, remplacer
-- 'active' par 'pending' ci-dessous ET dans le DEFAULT de la colonne "status".
create policy "listings_insert_own" on public.listings
  for insert to authenticated
  with check (auth.uid() = user_id and status = 'active');

-- Le propriétaire ne peut ni réactiver une annonce rejetée ni la mettre en attente
create policy "listings_update_own" on public.listings
  for update to authenticated
  using (auth.uid() = user_id and status in ('active', 'sold'))
  with check (auth.uid() = user_id and status in ('active', 'sold'));

create policy "listings_delete_own" on public.listings
  for delete to authenticated using (auth.uid() = user_id);

-- Favoris : privés
create policy "favorites_select_own" on public.favorites
  for select to authenticated using (auth.uid() = user_id);
create policy "favorites_insert_own" on public.favorites
  for insert to authenticated with check (auth.uid() = user_id);
create policy "favorites_delete_own" on public.favorites
  for delete to authenticated using (auth.uid() = user_id);

-- Utilisateurs bloqués : privés
create policy "blocked_select_own" on public.blocked_users
  for select to authenticated using (auth.uid() = blocker_id);
create policy "blocked_insert_own" on public.blocked_users
  for insert to authenticated with check (auth.uid() = blocker_id);
create policy "blocked_delete_own" on public.blocked_users
  for delete to authenticated using (auth.uid() = blocker_id);

-- Signalements : on peut en créer, mais pas les lire (consultation via le dashboard)
create policy "reports_insert_own" on public.reports
  for insert to authenticated with check (auth.uid() = reporter_id);

-- =====================================================================
-- Stockage des photos : bucket public en lecture, écriture dans son dossier
-- =====================================================================
insert into storage.buckets (id, name, public)
values ('listing-images', 'listing-images', true)
on conflict (id) do nothing;

create policy "listing_images_read" on storage.objects
  for select using (bucket_id = 'listing-images');

create policy "listing_images_insert_own" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'listing-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "listing_images_delete_own" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'listing-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- =====================================================================
-- Suppression de compte (exigée par Google Play)
-- =====================================================================
-- Les photos sont supprimées côté application (API Storage) AVANT cet appel :
-- supprimer des lignes de storage.objects en SQL laisserait les fichiers orphelins.
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer set search_path = public, auth
as $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;
  -- cascade : profiles -> listings, favorites, reports
  delete from auth.users where id = auth.uid();
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- =====================================================================
-- Modération : annonces signalées (à consulter dans le Table Editor)
-- =====================================================================
create or replace view public.reported_listings as
select l.id, l.title, l.status, l.user_id,
       count(r.id)                  as reports_count,
       array_agg(distinct r.reason) as reasons,
       max(r.created_at)            as last_report_at
from public.listings l
join public.reports r on r.listing_id = l.id
group by l.id
order by reports_count desc;

revoke all on public.reported_listings from anon, authenticated;
