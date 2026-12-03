-- =====================================================================
-- Migration à exécuter UNE FOIS sur un projet qui a déjà reçu schema.sql
-- (signalements complets + suppression de compte + vue de modération)
-- =====================================================================

alter table public.reports add column if not exists details text;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'reports_reason_check') then
    alter table public.reports add constraint reports_reason_check
      check (reason in ('spam', 'fake', 'wrong_category', 'prohibited', 'sold', 'other'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'reports_details_len') then
    alter table public.reports add constraint reports_details_len
      check (char_length(details) <= 500);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'reports_unique_per_user') then
    alter table public.reports add constraint reports_unique_per_user
      unique (listing_id, reporter_id);
  end if;
end $$;

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer set search_path = public, auth
as $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;
  delete from auth.users where id = auth.uid();
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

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
