-- Friends: friend codes, row level security, requests, friendships, limits.
begin;
select no_plan();

-- Users: A, B, C, D (friends and strangers), E (full list), F (full outgoing requests).
insert into auth.users (id) values
  ('aaaaaaaa-0000-0000-0000-000000000001'), ('aaaaaaaa-0000-0000-0000-000000000002'),
  ('aaaaaaaa-0000-0000-0000-000000000003'), ('aaaaaaaa-0000-0000-0000-000000000004'),
  ('aaaaaaaa-0000-0000-0000-00000000000e'), ('aaaaaaaa-0000-0000-0000-00000000000f');
update public.profiles set snapshot = jsonb_build_object('club', 'club-' || right(user_id::text, 1));

create temp table codes as select right(user_id::text, 1) as who, friend_code as code from public.profiles;
grant select on codes to authenticated;

select matches((select code from codes where who = '1'), '^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{10}$', 'friend code format');
select is((select count(distinct friend_code) from public.profiles)::int, 6, 'codes are unique');
select throws_ok($$update public.profiles set snapshot = '[1]' where user_id = 'aaaaaaaa-0000-0000-0000-000000000001'$$,
  '23514', null, 'snapshot must be an object');

-- A stranger (C) ----------------------------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000003', true);

select is((select count(*) from public.profiles where user_id = 'aaaaaaaa-0000-0000-0000-000000000001')::int, 0,
  'a stranger cannot read a profile');
select is((select count(*) from public.profiles)::int, 1, 'a stranger reads only their own profile');
select is(public.lookup_code(lower(substr((select code from codes where who = '1'), 1, 4)) || '-' ||
                             substr((select code from codes where who = '1'), 5))->>'relation', 'none',
  'lookup by code ignores case and dashes');
select is(public.lookup_code((select code from codes where who = '1'))->'snapshot'->>'club', 'club-1',
  'lookup returns the snapshot');
select is(public.lookup_code((select code from codes where who = '3'))->>'error', 'own_code', 'lookup of own code');
select is(public.lookup_code('ZZZZZZZZZZ')->>'error', 'unknown_code', 'lookup of an unknown code');

update public.profiles set snapshot = '{"hacked":true}' where user_id = 'aaaaaaaa-0000-0000-0000-000000000001';
select throws_ok($$update public.profiles set friend_code = 'AAAAAAAAAA' where user_id = 'aaaaaaaa-0000-0000-0000-000000000003'$$,
  '42501', null, 'the friend code cannot be changed');
select throws_ok($$insert into public.friendships (user_a, user_b) values ('aaaaaaaa-0000-0000-0000-000000000003', 'aaaaaaaa-0000-0000-0000-000000000004')$$,
  '42501', null, 'friendships cannot be written directly');
select throws_ok($$insert into public.friend_requests (from_user, to_user) values ('aaaaaaaa-0000-0000-0000-000000000003', 'aaaaaaaa-0000-0000-0000-000000000004')$$,
  '42501', null, 'requests cannot be written directly');
select throws_ok($$select public._relation('aaaaaaaa-0000-0000-0000-000000000003', 'aaaaaaaa-0000-0000-0000-000000000004')$$,
  '42501', null, 'internal helpers are not callable');
update public.profiles set snapshot = '{"mine":true}' where user_id = 'aaaaaaaa-0000-0000-0000-000000000003';
select is((select snapshot->>'mine' from public.profiles where user_id = 'aaaaaaaa-0000-0000-0000-000000000003'), 'true',
  'the owner updates their snapshot');

reset role;
select is((select snapshot->>'club' from public.profiles where user_id = 'aaaaaaaa-0000-0000-0000-000000000001'), 'club-1',
  'a stranger changed nothing');

-- Request, accept, friendship (A -> B) ------------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000001', true);
select is(public.send_request((select code from codes where who = '2'))->>'relation', 'sent', 'request sent');
select is(public.send_request((select code from codes where who = '2'))->>'error', 'already_pending', 'second request');
select is(public.send_request((select code from codes where who = '1'))->>'error', 'own_code', 'request to self');
select is(public.send_request('ZZZZZZZZZZ')->>'error', 'unknown_code', 'request to an unknown code');
select is(public.lookup_code((select code from codes where who = '2'))->>'relation', 'sent', 'relation sent');

select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000002', true);
select is(public.lookup_code((select code from codes where who = '1'))->>'relation', 'received', 'relation received');
select is((select count(*) from public.profiles where user_id = 'aaaaaaaa-0000-0000-0000-000000000001')::int, 1,
  'the receiver sees the requester profile');
select is((select count(*) from public.friend_requests)::int, 1, 'the receiver sees the request');
select is(public.respond_request((select id from public.friend_requests limit 1), true)->>'ok', 'true', 'accepted');
select is((select count(*) from public.friend_requests)::int, 0, 'the request is gone');
select is((select count(*) from public.friendships)::int, 1, 'one friendship row');
select is(public.send_request((select code from codes where who = '1'))->>'error', 'already_friends', 'already friends');

select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000003', true);
select is((select count(*) from public.friendships)::int, 0, 'a stranger does not see the friendship');

select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000001', true);
select is((select count(*) from public.profiles where user_id = 'aaaaaaaa-0000-0000-0000-000000000002')::int, 1,
  'a friend profile is readable');
select is(public.lookup_code((select code from codes where who = '2'))->>'relation', 'friend', 'relation friend');

-- Decline, cancel, wrong receiver ----------------------------------------------------------------
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000003', true);
select public.send_request((select code from codes where who = '1'));
select public.send_request((select code from codes where who = '2'));
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000001', true);
select is(public.respond_request((select id from public.friend_requests where from_user = 'aaaaaaaa-0000-0000-0000-000000000003'), false)->>'ok',
  'true', 'declined');
select is((select count(*) from public.friendships)::int, 1, 'declining makes no friendship');
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000004', true);
select public.send_request((select code from codes where who = '1'));
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000002', true);
select is(public.respond_request((select id from public.friend_requests where to_user = 'aaaaaaaa-0000-0000-0000-000000000001' limit 1), true)->>'error',
  'not_found', 'only the receiver can respond');
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000003', true);
select is(public.cancel_request((select id from public.friend_requests where from_user = 'aaaaaaaa-0000-0000-0000-000000000003'))->>'ok',
  'true', 'cancelled by the sender');
select is(public.cancel_request(gen_random_uuid())->>'error', 'not_found', 'cancel of an unknown request');

-- Mutual requests become one friendship (D -> A while A -> D is pending) ---------------------------
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000001', true);
select public.send_request((select code from codes where who = '4'));
select is((select count(*) from public.friend_requests where from_user = 'aaaaaaaa-0000-0000-0000-000000000004')::int, 0,
  'the earlier request from D to A is consumed');
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000004', true);
select is(public.lookup_code((select code from codes where who = '1'))->>'relation', 'friend', 'D and A are friends');
select is((select count(*) from public.friendships)::int, 1, 'D sees exactly one friendship row (with A)');

-- Remove is mutual ------------------------------------------------------------------------------
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000001', true);
select is(public.remove_friend('aaaaaaaa-0000-0000-0000-000000000002')->>'ok', 'true', 'friend removed');
select is(public.remove_friend('aaaaaaaa-0000-0000-0000-000000000002')->>'error', 'not_found', 'remove twice');
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000002', true);
select is((select count(*) from public.friendships)::int, 0, 'the other side lost the friend too');

-- Limits --------------------------------------------------------------------------------------------
reset role;
insert into auth.users (id) select gen_random_uuid() from generate_series(1, 150);
create temp table extra as select id, row_number() over () as n from auth.users
  where id not in (select user_id from public.profiles where friend_code in (select code from codes));
-- E: 100 friends; F: 50 outgoing requests.
insert into public.friendships (user_a, user_b)
  select least(id, 'aaaaaaaa-0000-0000-0000-00000000000e'), greatest(id, 'aaaaaaaa-0000-0000-0000-00000000000e')
  from extra where n <= 100;
insert into public.friend_requests (from_user, to_user)
  select 'aaaaaaaa-0000-0000-0000-00000000000f', id from extra where n > 100;
set local role authenticated;
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-000000000001', true);
select is(public.send_request((select code from codes where who = 'e'))->>'error', 'their_list_full', 'their list is full');
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-00000000000e', true);
select is(public.send_request((select code from codes where who = '1'))->>'error', 'my_list_full', 'my list is full');
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-00000000000f', true);
select is(public.send_request((select code from codes where who = '1'))->>'error', 'too_many_requests', 'too many requests');

reset role;
insert into public.friend_requests (from_user, to_user) values ('aaaaaaaa-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000e');
set local role authenticated;
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-00000000000e', true);
select is(public.respond_request((select id from public.friend_requests where from_user = 'aaaaaaaa-0000-0000-0000-000000000001'), true)->>'error',
  'my_list_full', 'accepting with a full list');

reset role;
select * from finish();
rollback;
