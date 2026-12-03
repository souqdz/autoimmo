-- Migration 03 : limiter les champs de profil exposés par l'API
-- À exécuter une fois sur un projet existant ayant déjà appliqué schema.sql.

revoke select on public.profiles from anon, authenticated;
grant select (id, full_name, account_type, verified, created_at)
  on public.profiles to anon, authenticated;
