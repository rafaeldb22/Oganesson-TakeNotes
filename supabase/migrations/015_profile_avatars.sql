-- Migration 15: profile photos that friends can see
-- Run ONCE in Supabase → SQL Editor → New query → Run.
--
-- The full photo stays private in Storage; profiles.avatar holds a small JPEG
-- thumbnail (base64) that anyone who can find you by @username sees.
-- Without it the app still works: friends just see your initial.

begin;

alter table public.profiles
  add column if not exists avatar text check (length(avatar) <= 40000);

create or replace function public.set_avatar(p_avatar text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'not_signed_in'; end if;
  update public.profiles set avatar = nullif(p_avatar, ''), updated_at = now()
  where user_id = auth.uid();
end $$;

-- The return type changes, so the old versions have to go first.
drop function if exists public.search_users(text);
drop function if exists public.my_friends();

create function public.search_users(p_query text)
returns table (user_id uuid, username text, is_friend boolean, avatar text)
language sql stable security definer set search_path = '' as $$
  select p.user_id, p.username,
         exists (select 1 from public.friends f
                 where f.user_id = auth.uid() and f.friend_id = p.user_id),
         p.avatar
  from public.profiles p
  where auth.uid() is not null
    and length(public.clean_username(p_query)) >= 2
    and starts_with(p.username, public.clean_username(p_query))
    and p.user_id <> auth.uid()
  order by p.username
  limit 8
$$;

create function public.my_friends()
returns table (user_id uuid, username text, avatar text)
language sql stable security definer set search_path = '' as $$
  select p.user_id, p.username, p.avatar
  from public.friends f join public.profiles p on p.user_id = f.friend_id
  where f.user_id = auth.uid()
  order by p.username
$$;

revoke all on function public.set_avatar(text), public.search_users(text),
  public.my_friends() from public, anon;
grant execute on function public.set_avatar(text), public.search_users(text),
  public.my_friends() to authenticated;

commit;
