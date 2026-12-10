-- Çevrimiçi klanlar.
-- Klan sunucuda tutulur: kodla katılınır, üye listesi ve rütbeler herkese
-- görünür. Tablolara doğrudan erişim yoktur; her şey aşağıdaki RPC'lerle.
-- Kurma bedeli (elmas) cihazdaki cüzdandan düşülür; sunucu yalnız klanı tutar.

create table if not exists emu_aa.clans (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code ~ '^[A-Z0-9]{6}$'),
  name text not null check (char_length(name) between 3 and 18),
  tag text not null check (tag ~ '^[A-Z0-9ÇĞİÖŞÜ]{2,4}$'),
  color int not null default 0 check (color between 0 and 7),
  badge text not null default 'shield' check (char_length(badge) <= 16),
  owner uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);
alter table emu_aa.clans enable row level security;
revoke all on emu_aa.clans from anon, authenticated;

create table if not exists emu_aa.clan_members (
  user_id uuid primary key references auth.users(id) on delete cascade,
  clan_id uuid not null references emu_aa.clans(id) on delete cascade,
  nickname text not null check (char_length(nickname) between 1 and 18),
  xp int not null default 0 check (xp between 0 and 100000),
  emotes text[] not null default '{}',
  joined_at timestamptz not null default now()
);
create index if not exists clan_members_clan on emu_aa.clan_members (clan_id);
alter table emu_aa.clan_members enable row level security;
revoke all on emu_aa.clan_members from anon, authenticated;

-- Bir klanda en çok bu kadar üye olur.
create or replace function emu_aa._clan_limit() returns int language sql immutable as $$ select 30 $$;

-- Klanın tamamı: bilgiler + üyeler (XP'ye göre).
create or replace function emu_aa._clan_json(p_clan uuid, p_uid uuid)
returns jsonb language sql stable security definer set search_path = emu_aa, public as $$
  select jsonb_build_object(
    'id', c.id, 'code', c.code, 'name', c.name, 'tag', c.tag, 'color', c.color, 'badge', c.badge,
    'founder', c.owner = p_uid,
    'members', coalesce((
      select jsonb_agg(jsonb_build_object(
        'user', m.user_id, 'nickname', m.nickname, 'xp', m.xp, 'emotes', m.emotes,
        'owner', m.user_id = c.owner, 'me', m.user_id = p_uid
      ) order by m.xp desc, m.joined_at)
      from emu_aa.clan_members m where m.clan_id = c.id
    ), '[]'::jsonb)
  )
  from emu_aa.clans c where c.id = p_clan;
$$;

create or replace function emu_aa.clan_create(p_name text, p_tag text, p_color int, p_badge text, p_nickname text)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  v_code text;
  v_id uuid;
  abc text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if exists (select 1 from emu_aa.clan_members where user_id = uid) then raise exception 'already_in_clan'; end if;
  loop
    v_code := '';
    for i in 1..6 loop
      v_code := v_code || substr(abc, 1 + floor(random() * length(abc))::int, 1);
    end loop;
    exit when not exists (select 1 from emu_aa.clans where code = v_code);
  end loop;
  insert into emu_aa.clans (code, name, tag, color, badge, owner)
  values (v_code, trim(p_name), upper(trim(p_tag)), coalesce(p_color, 0), coalesce(p_badge, 'shield'), uid)
  returning id into v_id;
  insert into emu_aa.clan_members (user_id, clan_id, nickname, xp)
  values (uid, v_id, left(coalesce(nullif(trim(p_nickname), ''), 'Oyuncu'), 18), 20);
  return emu_aa._clan_json(v_id, uid);
end $$;

create or replace function emu_aa.clan_join(p_code text, p_nickname text)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  v_id uuid;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if exists (select 1 from emu_aa.clan_members where user_id = uid) then raise exception 'already_in_clan'; end if;
  select id into v_id from emu_aa.clans where code = upper(trim(p_code));
  if v_id is null then raise exception 'clan_not_found'; end if;
  if (select count(*) from emu_aa.clan_members where clan_id = v_id) >= emu_aa._clan_limit() then
    raise exception 'clan_full';
  end if;
  insert into emu_aa.clan_members (user_id, clan_id, nickname)
  values (uid, v_id, left(coalesce(nullif(trim(p_nickname), ''), 'Oyuncu'), 18));
  return emu_aa._clan_json(v_id, uid);
end $$;

-- Kendi klanım (yoksa null).
create or replace function emu_aa.clan_get()
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  v_id uuid;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select clan_id into v_id from emu_aa.clan_members where user_id = uid;
  if v_id is null then return null; end if;
  return emu_aa._clan_json(v_id, uid);
end $$;

-- Kendi XP'mi, emotlarımı ve adımı günceller; kurucu klan rozetini de.
create or replace function emu_aa.clan_update_me(p_xp int, p_emotes text[], p_nickname text, p_badge text)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  v_id uuid;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select clan_id into v_id from emu_aa.clan_members where user_id = uid;
  if v_id is null then return null; end if;
  update emu_aa.clan_members
     set xp = greatest(xp, least(coalesce(p_xp, 0), 100000)),
         emotes = coalesce(p_emotes[1:16], emotes),
         nickname = left(coalesce(nullif(trim(p_nickname), ''), nickname), 18)
   where user_id = uid;
  if p_badge is not null then
    update emu_aa.clans set badge = left(p_badge, 16) where id = v_id and owner = uid;
  end if;
  return emu_aa._clan_json(v_id, uid);
end $$;

-- Klandan ayrılır. Kurucu ayrılırsa en yüksek XP'li üye kurucu olur;
-- kimse kalmazsa klan silinir.
create or replace function emu_aa.clan_leave()
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  v_id uuid;
  v_next uuid;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  delete from emu_aa.clan_members where user_id = uid returning clan_id into v_id;
  if v_id is null then return; end if;
  select user_id into v_next from emu_aa.clan_members where clan_id = v_id order by xp desc, joined_at limit 1;
  if v_next is null then
    delete from emu_aa.clans where id = v_id;
  else
    update emu_aa.clans set owner = v_next where id = v_id and (owner = uid or owner is null);
  end if;
end $$;

-- Bir üye hangi yolla silinirse silinsin (ayrılma, çıkarılma, "Online
-- verilerimi sil", 30 günlük anonim kimlik temizliği): boş klan silinir,
-- kurucusu kalmayan klanın kurucusu en yüksek XP'li üye olur.
create or replace function emu_aa._clan_after_member_delete()
returns trigger language plpgsql security definer set search_path = emu_aa, public as $$
declare v_next uuid;
begin
  select user_id into v_next from emu_aa.clan_members where clan_id = old.clan_id order by xp desc, joined_at limit 1;
  if v_next is null then
    delete from emu_aa.clans where id = old.clan_id;
  else
    update emu_aa.clans set owner = v_next where id = old.clan_id and (owner is null or owner = old.user_id);
  end if;
  return null;
end $$;
revoke all on function emu_aa._clan_after_member_delete() from public, anon, authenticated;
drop trigger if exists clan_member_deleted on emu_aa.clan_members;
create trigger clan_member_deleted after delete on emu_aa.clan_members
  for each row execute function emu_aa._clan_after_member_delete();

-- Kurucu bir üyeyi klandan çıkarır.
create or replace function emu_aa.clan_kick(p_user uuid)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  v_id uuid;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select id into v_id from emu_aa.clans where owner = uid;
  if v_id is null then raise exception 'not_owner'; end if;
  if p_user = uid then raise exception 'cannot_kick_self'; end if;
  delete from emu_aa.clan_members where user_id = p_user and clan_id = v_id;
  return emu_aa._clan_json(v_id, uid);
end $$;

revoke all on function emu_aa._clan_json(uuid, uuid) from public, anon, authenticated;
revoke all on function emu_aa.clan_create(text, text, int, text, text) from public, anon;
revoke all on function emu_aa.clan_join(text, text) from public, anon;
revoke all on function emu_aa.clan_get() from public, anon;
revoke all on function emu_aa.clan_update_me(int, text[], text, text) from public, anon;
revoke all on function emu_aa.clan_leave() from public, anon;
revoke all on function emu_aa.clan_kick(uuid) from public, anon;
grant execute on function emu_aa.clan_create(text, text, int, text, text) to authenticated;
grant execute on function emu_aa.clan_join(text, text) to authenticated;
grant execute on function emu_aa.clan_get() to authenticated;
grant execute on function emu_aa.clan_update_me(int, text[], text, text) to authenticated;
grant execute on function emu_aa.clan_leave() to authenticated;
grant execute on function emu_aa.clan_kick(uuid) to authenticated;

-- App Store 1.2: klan üyesi şikâyeti. Şikâyetler emu_aa.reports tablosuna
-- yazılır (oda yerine klan kodu room_code alanında, başında "KLAN:").
create or replace function emu_aa.clan_report(p_user uuid, p_reason text)
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare uid uuid := auth.uid(); v_clan uuid; v_nick text; v_code text;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if p_user = uid then raise exception 'cannot_report_self'; end if;
  if p_reason not in ('nickname', 'cheating', 'other') then raise exception 'bad_reason'; end if;
  select clan_id into v_clan from emu_aa.clan_members where user_id = uid;
  select m.nickname, c.code into v_nick, v_code
    from emu_aa.clan_members m join emu_aa.clans c on c.id = m.clan_id
   where m.user_id = p_user and m.clan_id = v_clan;
  if v_nick is null then raise exception 'not_in_clan'; end if;
  if exists(select 1 from emu_aa.reports where reporter = uid and reported = p_user and room_code = 'KLAN:' || v_code) then return; end if;
  insert into emu_aa.reports(room_id, room_code, reporter, reported, reported_nickname, reason)
    values (null, 'KLAN:' || v_code, uid, p_user, v_nick, p_reason);
end $$;
revoke all on function emu_aa.clan_report(uuid, text) from public, anon;
grant execute on function emu_aa.clan_report(uuid, text) to authenticated;
