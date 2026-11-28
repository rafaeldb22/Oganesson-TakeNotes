-- Migration 14: subfolders and folder order
-- Run ONCE in Supabase → SQL Editor → New query → Run.
--
-- Without it the app still works: subfolders and their order stay on each
-- device instead of syncing.

begin;

alter table public.folders
  add column if not exists parent_id uuid references public.folders (id) on delete set null,
  add column if not exists position double precision;

create index if not exists folders_parent_idx on public.folders (parent_id);

commit;
