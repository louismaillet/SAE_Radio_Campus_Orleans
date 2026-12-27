-- Notifications proposées à toutes les radios : chaque radio autorise ou refuse.
-- À coller dans Supabase > SQL Editor > Run, après notifications.sql. Relançable, n'efface rien.

-- Radio (slug) qui a envoyé la notification. Vide pour les anciennes : elles ne sont pas proposées.
alter table public.notifications add column if not exists radio_auteur text;

-- Dans la première version de la table, "auteur" était un identifiant Supabase Auth (uuid).
-- C'est maintenant le nom du gérant : sans ce changement, tout envoi échoue (erreur 500).
alter table public.notifications drop constraint if exists notifications_auteur_fkey;
alter table public.notifications alter column auteur type text using auteur::text;

-- Une seule réponse par radio et par notification (clé primaire) : impossible d'envoyer deux fois.
create table if not exists public.decisions_notifications (
  notification_id bigint not null references public.notifications (id) on delete cascade,
  radio_id text not null, -- slug de la radio qui répond
  autorisee boolean not null,
  auteur text not null, -- nom du gérant qui a répondu
  decidee_le timestamptz not null default now(),
  primary key (notification_id, radio_id)
);

-- Comme "notifications" : seule la fonction envoyer-notification y accède.
alter table public.decisions_notifications enable row level security;
