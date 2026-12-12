-- Friends: club profiles with a friend code, friend requests, friendships.
-- Every write goes through the security definer functions at the bottom; the tables are read-only
-- for clients except the owner's own profile snapshot.

create table public.profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  friend_code text not null unique check (friend_code ~ '^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{10}$'),
  snapshot jsonb check (snapshot is null or (jsonb_typeof(snapshot) = 'object' and octet_length(snapshot::text) <= 65536)),
  updated_at timestamptz not null default now()
);

create table public.friend_requests (
  id uuid primary key default gen_random_uuid(),
  from_user uuid not null references auth.users (id) on delete cascade,
  to_user uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (from_user, to_user),
  check (from_user <> to_user)
);
create index friend_requests_to_user_idx on public.friend_requests (to_user);

create table public.friendships (
  user_a uuid not null references auth.users (id) on delete cascade,
  user_b uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_a, user_b),
  check (user_a < user_b)
);
create index friendships_user_b_idx on public.friendships (user_b);

-- Friend code: 10 characters of the 31-letter alphabet (no 0 O 1 I L) from a CSPRNG uuid.
-- The modulo bias is irrelevant: the code is an address, not a secret.
create function public._new_friend_code() returns text
language plpgsql volatile set search_path = '' as $$
declare
  alphabet constant text := '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
  bytes bytea := decode(replace(gen_random_uuid()::text, '-', ''), 'hex');
  code text := '';
begin
  for i in 0..9 loop
    code := code || substr(alphabet, get_byte(bytes, i) % 31 + 1, 1);
  end loop;
  return code;
end $$;

create function public._handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  for attempt in 1..10 loop
    begin
      insert into public.profiles (user_id, friend_code) values (new.id, public._new_friend_code());
      return new;
    exception when unique_violation then
      if exists (select 1 from public.profiles where user_id = new.id) then return new; end if;
    end;
  end loop;
  raise exception 'could not generate a friend code';
end $$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function public._handle_new_user();

create function public._touch_profile() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;

create trigger profiles_touch before update on public.profiles
  for each row execute function public._touch_profile();

-- Row level security -------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.friend_requests enable row level security;
alter table public.friendships enable row level security;

revoke all on public.profiles, public.friend_requests, public.friendships from anon, authenticated;
grant select on public.profiles, public.friend_requests, public.friendships to authenticated;
grant update (snapshot) on public.profiles to authenticated;

create policy friendships_select on public.friendships for select to authenticated
  using (user_a = (select auth.uid()) or user_b = (select auth.uid()));

create policy friend_requests_select on public.friend_requests for select to authenticated
  using (from_user = (select auth.uid()) or to_user = (select auth.uid()));

-- A profile is visible to its owner, to friends, and to the receiver of a pending request from
-- the owner (so the request list can show who is asking).
create policy profiles_select on public.profiles for select to authenticated
  using (
    user_id = (select auth.uid())
    or exists (select 1 from public.friendships f
               where (f.user_a = (select auth.uid()) and f.user_b = profiles.user_id)
                  or (f.user_b = (select auth.uid()) and f.user_a = profiles.user_id))
    or exists (select 1 from public.friend_requests r
               where r.from_user = profiles.user_id and r.to_user = (select auth.uid()))
  );

create policy profiles_update_own on public.profiles for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Functions ----------------------------------------------------------------------------------

create function public._normalise_code(code text) returns text
language sql immutable set search_path = '' as
$$ select upper(regexp_replace(coalesce(code, ''), '[^A-Za-z0-9]', '', 'g')) $$;

-- Serialises everything that touches either user, so limits and mutual requests are exact.
create function public._lock_users(a uuid, b uuid) returns void
language plpgsql set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(hashtextextended(least(a, b)::text, 0));
  perform pg_advisory_xact_lock(hashtextextended(greatest(a, b)::text, 0));
end $$;

create function public._friend_count(uid uuid) returns int
language sql stable security definer set search_path = '' as
$$ select count(*)::int from public.friendships where user_a = uid or user_b = uid $$;

create function public._are_friends(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = '' as
$$ select exists (select 1 from public.friendships where user_a = least(a, b) and user_b = greatest(a, b)) $$;

-- 'none' | 'friend' | 'sent' (I asked them) | 'received' (they asked me)
create function public._relation(me uuid, other uuid) returns text
language sql stable security definer set search_path = '' as $$
  select case
    when public._are_friends(me, other) then 'friend'
    when exists (select 1 from public.friend_requests where from_user = me and to_user = other) then 'sent'
    when exists (select 1 from public.friend_requests where from_user = other and to_user = me) then 'received'
    else 'none' end
$$;

create function public.lookup_code(code text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := (select auth.uid());
  prof public.profiles;
begin
  select * into prof from public.profiles where friend_code = public._normalise_code(code);
  if prof.user_id is null then return jsonb_build_object('error', 'unknown_code'); end if;
  if prof.user_id = me then return jsonb_build_object('error', 'own_code'); end if;
  return jsonb_build_object('ok', true, 'user_id', prof.user_id, 'snapshot', prof.snapshot,
                            'updated_at', prof.updated_at, 'relation', public._relation(me, prof.user_id));
end $$;

create function public.send_request(code text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := (select auth.uid());
  target uuid;
begin
  select user_id into target from public.profiles where friend_code = public._normalise_code(code);
  if target is null then return jsonb_build_object('error', 'unknown_code'); end if;
  if target = me then return jsonb_build_object('error', 'own_code'); end if;
  perform public._lock_users(me, target);

  if public._are_friends(me, target) then return jsonb_build_object('error', 'already_friends'); end if;
  if exists (select 1 from public.friend_requests where from_user = me and to_user = target) then
    return jsonb_build_object('error', 'already_pending');
  end if;
  if public._friend_count(me) >= 100 then return jsonb_build_object('error', 'my_list_full'); end if;
  if public._friend_count(target) >= 100 then return jsonb_build_object('error', 'their_list_full'); end if;

  -- they already asked me: asking back means yes
  if exists (select 1 from public.friend_requests where from_user = target and to_user = me) then
    insert into public.friendships (user_a, user_b) values (least(me, target), greatest(me, target));
    delete from public.friend_requests where from_user = target and to_user = me;
    return jsonb_build_object('ok', true, 'relation', 'friend');
  end if;

  if (select count(*) from public.friend_requests where from_user = me) >= 50 then
    return jsonb_build_object('error', 'too_many_requests');
  end if;
  insert into public.friend_requests (from_user, to_user) values (me, target);
  return jsonb_build_object('ok', true, 'relation', 'sent');
end $$;

create function public.respond_request(request_id uuid, accept boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := (select auth.uid());
  req public.friend_requests;
begin
  select * into req from public.friend_requests where id = request_id and to_user = me;
  if req.id is null then return jsonb_build_object('error', 'not_found'); end if;
  perform public._lock_users(me, req.from_user);
  -- locked now: the request may have been cancelled meanwhile
  select * into req from public.friend_requests where id = request_id and to_user = me;
  if req.id is null then return jsonb_build_object('error', 'not_found'); end if;

  if accept then
    if public._friend_count(me) >= 100 then return jsonb_build_object('error', 'my_list_full'); end if;
    if public._friend_count(req.from_user) >= 100 then return jsonb_build_object('error', 'their_list_full'); end if;
    insert into public.friendships (user_a, user_b)
      values (least(me, req.from_user), greatest(me, req.from_user)) on conflict do nothing;
  end if;
  delete from public.friend_requests where id = req.id;
  return jsonb_build_object('ok', true);
end $$;

create function public.cancel_request(request_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.friend_requests where id = request_id and from_user = (select auth.uid());
  if not found then return jsonb_build_object('error', 'not_found'); end if;
  return jsonb_build_object('ok', true);
end $$;

create function public.remove_friend(friend_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me uuid := (select auth.uid());
begin
  delete from public.friendships where user_a = least(me, friend_id) and user_b = greatest(me, friend_id);
  if not found then return jsonb_build_object('error', 'not_found'); end if;
  return jsonb_build_object('ok', true);
end $$;

-- Only the public API is callable; helpers and triggers are internal.
revoke all on function
  public._new_friend_code(), public._handle_new_user(), public._touch_profile(), public._normalise_code(text),
  public._lock_users(uuid, uuid), public._friend_count(uuid), public._are_friends(uuid, uuid),
  public._relation(uuid, uuid), public.lookup_code(text), public.send_request(text),
  public.respond_request(uuid, boolean), public.cancel_request(uuid), public.remove_friend(uuid)
  from public, anon, authenticated;
grant execute on function
  public.lookup_code(text), public.send_request(text), public.respond_request(uuid, boolean),
  public.cancel_request(uuid), public.remove_friend(uuid)
  to authenticated;
