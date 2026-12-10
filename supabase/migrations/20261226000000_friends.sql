-- Çevrimiçi arkadaşlar.
-- Oyuncu takma adıyla bulunur, istek gönderilir; karşı taraf onaylarsa
-- arkadaş olunur. Uygulama açıkken düzenli "buradayım" sinyali gönderir,
-- son 90 saniyede sinyal gelen arkadaş çevrimiçi görünür. Çevrimiçi
-- arkadaş odaya davet edilebilir. Tablolara doğrudan erişim yoktur.

create table if not exists emu_aa.player_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  nickname text not null check (char_length(nickname) between 2 and 18),
  last_seen timestamptz not null default now()
);
create unique index if not exists player_profiles_nick on emu_aa.player_profiles (lower(nickname));
alter table emu_aa.player_profiles enable row level security;
revoke all on emu_aa.player_profiles from anon, authenticated;

-- a: isteği gönderen, b: alan. Onaylanınca status = 'accepted'.
create table if not exists emu_aa.friend_links (
  a uuid not null references auth.users(id) on delete cascade,
  b uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  primary key (a, b),
  check (a <> b)
);
create index if not exists friend_links_b on emu_aa.friend_links (b);
alter table emu_aa.friend_links enable row level security;
revoke all on emu_aa.friend_links from anon, authenticated;

create table if not exists emu_aa.room_invites (
  id bigserial primary key,
  from_user uuid not null references auth.users(id) on delete cascade,
  to_user uuid not null references auth.users(id) on delete cascade,
  room_code text not null,
  created_at timestamptz not null default now(),
  unique (from_user, to_user, room_code)
);
create index if not exists room_invites_to on emu_aa.room_invites (to_user);
alter table emu_aa.room_invites enable row level security;
revoke all on emu_aa.room_invites from anon, authenticated;

create or replace function emu_aa._is_online(p_ts timestamptz) returns boolean
language sql stable as $$ select p_ts > now() - interval '90 seconds' $$;

-- Bana gelen, süresi geçmemiş oda davetleri (10 dk).
create or replace function emu_aa._my_invites(p_uid uuid) returns jsonb
language sql stable security definer set search_path = emu_aa, public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', i.id, 'user', i.from_user, 'nickname', coalesce(p.nickname, '?'), 'room', i.room_code
  ) order by i.created_at desc), '[]'::jsonb)
  from emu_aa.room_invites i
  left join emu_aa.player_profiles p on p.user_id = i.from_user
  where i.to_user = p_uid and i.created_at > now() - interval '10 minutes';
$$;

-- "Buradayım": adı kaydeder, son görülmeyi yeniler; bekleyen istek sayısını
-- ve davetleri döndürür. Ad başkasınınsa ad değişmez, taken = true döner.
create or replace function emu_aa.presence_ping(p_nickname text)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  v text := btrim(coalesce(p_nickname, ''));
  taken boolean;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if char_length(v) not between 2 and 18 then raise exception 'bad_nickname'; end if;
  taken := exists (select 1 from emu_aa.player_profiles where lower(nickname) = lower(v) and user_id <> uid);
  if taken then
    update emu_aa.player_profiles set last_seen = now() where user_id = uid;
  else
    insert into emu_aa.player_profiles (user_id, nickname, last_seen) values (uid, v, now())
    on conflict (user_id) do update set nickname = excluded.nickname, last_seen = now();
  end if;
  delete from emu_aa.room_invites where created_at < now() - interval '1 day';
  return jsonb_build_object(
    'taken', taken,
    'registered', exists (select 1 from emu_aa.player_profiles where user_id = uid),
    'incoming', (select count(*) from emu_aa.friend_links where b = uid and status = 'pending'),
    'invites', emu_aa._my_invites(uid)
  );
end $$;

-- Arkadaş listesi, gelen ve giden istekler, davetler.
create or replace function emu_aa.friends_state()
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  return jsonb_build_object(
    'friends', coalesce((
      select jsonb_agg(jsonb_build_object('user', p.user_id, 'nickname', p.nickname, 'online', emu_aa._is_online(p.last_seen))
        order by emu_aa._is_online(p.last_seen) desc, lower(p.nickname))
      from emu_aa.friend_links l
      join emu_aa.player_profiles p on p.user_id = case when l.a = uid then l.b else l.a end
      where l.status = 'accepted' and (l.a = uid or l.b = uid)
    ), '[]'::jsonb),
    'incoming', coalesce((
      select jsonb_agg(jsonb_build_object('user', p.user_id, 'nickname', p.nickname) order by l.created_at desc)
      from emu_aa.friend_links l join emu_aa.player_profiles p on p.user_id = l.a
      where l.b = uid and l.status = 'pending'
    ), '[]'::jsonb),
    'outgoing', coalesce((
      select jsonb_agg(jsonb_build_object('user', p.user_id, 'nickname', p.nickname) order by l.created_at desc)
      from emu_aa.friend_links l join emu_aa.player_profiles p on p.user_id = l.b
      where l.a = uid and l.status = 'pending'
    ), '[]'::jsonb),
    'invites', emu_aa._my_invites(uid)
  );
end $$;

-- Ada göre istek gönderir. Karşı taraf zaten bana istek gönderdiyse doğrudan
-- arkadaş olunur. Dönen status: 'sent' | 'accepted' | 'already'.
create or replace function emu_aa.friend_request(p_name text)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  target uuid;
  st text;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if not exists (select 1 from emu_aa.player_profiles where user_id = uid) then raise exception 'no_profile'; end if;
  select user_id into target from emu_aa.player_profiles where lower(nickname) = lower(btrim(p_name));
  if target is null then raise exception 'not_found'; end if;
  if target = uid then raise exception 'self'; end if;
  select status into st from emu_aa.friend_links where a = uid and b = target;
  if st is not null then return jsonb_build_object('status', 'already'); end if;
  select status into st from emu_aa.friend_links where a = target and b = uid;
  if st = 'accepted' then return jsonb_build_object('status', 'already'); end if;
  if st = 'pending' then
    update emu_aa.friend_links set status = 'accepted' where a = target and b = uid;
    return jsonb_build_object('status', 'accepted');
  end if;
  if (select count(*) from emu_aa.friend_links where a = uid and status = 'pending') >= 30 then
    raise exception 'too_many_requests';
  end if;
  if (select count(*) from emu_aa.friend_links where (a = uid or b = uid) and status = 'accepted') >= 200 then
    raise exception 'too_many_friends';
  end if;
  insert into emu_aa.friend_links (a, b) values (uid, target);
  return jsonb_build_object('status', 'sent');
end $$;

-- Gelen isteği kabul eder ya da reddeder.
create or replace function emu_aa.friend_respond(p_user uuid, p_accept boolean)
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if p_accept then
    update emu_aa.friend_links set status = 'accepted' where a = p_user and b = uid and status = 'pending';
  else
    delete from emu_aa.friend_links where a = p_user and b = uid and status = 'pending';
  end if;
end $$;

-- Arkadaşı (ya da gönderdiğim isteği) siler.
create or replace function emu_aa.friend_remove(p_user uuid)
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  delete from emu_aa.friend_links where (a = uid and b = p_user) or (a = p_user and b = uid);
  delete from emu_aa.room_invites where (from_user = uid and to_user = p_user) or (from_user = p_user and to_user = uid);
end $$;

-- Çevrimiçi arkadaşı lobideki odama çağırır.
create or replace function emu_aa.friend_invite(p_user uuid, p_room text)
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if not exists (
    select 1 from emu_aa.friend_links
    where status = 'accepted' and ((a = uid and b = p_user) or (a = p_user and b = uid))
  ) then raise exception 'not_friends'; end if;
  if not exists (select 1 from emu_aa.rooms where code = upper(p_room) and status = 'lobby') then
    raise exception 'room_not_found';
  end if;
  if (select count(*) from emu_aa.room_invites where from_user = uid and created_at > now() - interval '1 minute') >= 20 then
    raise exception 'too_many_invites';
  end if;
  insert into emu_aa.room_invites (from_user, to_user, room_code) values (uid, p_user, upper(p_room))
  on conflict (from_user, to_user, room_code) do update set created_at = now();
end $$;

-- Daveti listeden kaldırır (katıldıktan ya da reddettikten sonra).
create or replace function emu_aa.invite_dismiss(p_id bigint)
returns void language plpgsql security definer set search_path = emu_aa, public as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  delete from emu_aa.room_invites where id = p_id and to_user = auth.uid();
end $$;

revoke all on function emu_aa.presence_ping(text), emu_aa.friends_state(), emu_aa.friend_request(text),
  emu_aa.friend_respond(uuid, boolean), emu_aa.friend_remove(uuid), emu_aa.friend_invite(uuid, text),
  emu_aa.invite_dismiss(bigint), emu_aa._my_invites(uuid) from public, anon;
grant execute on function emu_aa.presence_ping(text), emu_aa.friends_state(), emu_aa.friend_request(text),
  emu_aa.friend_respond(uuid, boolean), emu_aa.friend_remove(uuid), emu_aa.friend_invite(uuid, text),
  emu_aa.invite_dismiss(bigint) to authenticated;
