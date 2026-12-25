-- Réglages des pages radio (couleur, logo, flux, modules), partagés par tous les appareils.
-- À coller dans Supabase > SQL Editor > Run, après gerants.sql. Relançable sans danger.
-- Que du PostgreSQL standard : marche aussi avec PostgreSQL + PostgREST dans Docker
-- (il faut seulement créer le rôle avant : create role anon nologin;).

create table if not exists public.reglages_radio (
  radio_slug text primary key,
  donnees jsonb not null, -- voir RadioSettings.toJson dans l'app
  modifie_le timestamptz not null default now()
);

-- Personne ne lit ni n'écrit la table directement : seulement avec les fonctions ci-dessous.
alter table public.reglages_radio enable row level security;

-- 1) Réglages d'une radio (null si le gérant n'a jamais rien enregistré).
create or replace function public.lire_reglages(p_slug text)
returns jsonb
language sql stable
security definer
set search_path = public
as $$
  select donnees from public.reglages_radio where radio_slug = p_slug;
$$;

-- 2) Réglages de toutes les radios : { slug: réglages }, pour la liste.
-- Sans les modules : leurs images seraient trop lourdes à charger d'un coup.
create or replace function public.lire_tous_reglages()
returns jsonb
language sql stable
security definer
set search_path = public
as $$
  select coalesce(jsonb_object_agg(radio_slug, donnees - 'modules'), '{}'::jsonb) from public.reglages_radio;
$$;

-- 3) Un gérant enregistre les réglages de SA radio : elle est retrouvée avec son compte,
-- jamais avec ce qu'envoie l'app. Renvoie faux si les identifiants sont faux.
create or replace function public.enregistrer_reglages(p_utilisateur text, p_mot_de_passe text, p_donnees jsonb)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_slug text := public.radio_du_gerant(p_utilisateur, p_mot_de_passe);
begin
  if v_slug is null then
    return false;
  end if;
  if p_donnees is null or jsonb_typeof(p_donnees) <> 'object' then
    raise exception 'Réglages invalides.';
  end if;
  if octet_length(p_donnees::text) > 5000000 then
    raise exception 'Ta page est trop lourde : retire quelques images.';
  end if;
  insert into public.reglages_radio (radio_slug, donnees)
  values (v_slug, p_donnees || jsonb_build_object('radioId', v_slug))
  on conflict (radio_slug) do update set donnees = excluded.donnees, modifie_le = now();
  return true;
end;
$$;

grant execute on function public.lire_reglages(text) to anon;
grant execute on function public.lire_tous_reglages() to anon;
grant execute on function public.enregistrer_reglages(text, text, jsonb) to anon;
