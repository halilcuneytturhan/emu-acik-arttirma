-- Oyuncu şikâyeti ve oda sahibinin oyuncu çıkarması (App Store 1.2: kullanıcı
-- içeriği için şikâyet ve engelleme). Engelleme cihazda tutulur; sunucuya
-- yalnızca şikâyetler ve çıkarılan oyuncular yazılır.
--
-- Uygulama: Supabase → SQL Editor → bu dosyanın tamamını çalıştır.

-- 1) Şikâyetler: takma adın o anki kopyası saklanır ki oyuncu adını
--    değiştirse de inceleme yapılabilsin. Uygulama bu tabloyu okuyamaz;
--    yalnızca yönetici Supabase panelinden görür.
create table if not exists emu_aa.reports (
  id uuid primary key default gen_random_uuid(),
  room_id uuid references emu_aa.rooms(id) on delete set null,
  room_code text,
  reporter uuid not null,
  reported uuid not null,
  reported_nickname text not null,
  reason text not null check (reason in ('nickname', 'cheating', 'other')),
  created_at timestamptz not null default now(),
  unique (reporter, reported, room_id)
);
alter table emu_aa.reports enable row level security;
revoke all on emu_aa.reports from anon, authenticated;

-- 2) Odadan çıkarılanlar aynı odaya tekrar giremez.
create table if not exists emu_aa.room_bans (
  room_id uuid not null references emu_aa.rooms(id) on delete cascade,
  user_id uuid not null,
  created_at timestamptz not null default now(),
  primary key (room_id, user_id)
);
alter table emu_aa.room_bans enable row level security;
revoke all on emu_aa.room_bans from anon, authenticated;

create or replace function emu_aa.report_player(p_room uuid, p_user uuid, p_reason text)
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare uid uuid := auth.uid(); v_nick text; v_code text;
begin
  if uid is null then raise exception 'Oturum gerekli'; end if;
  if p_user = uid then raise exception 'Kendini şikâyet edemezsin'; end if;
  if p_reason not in ('nickname', 'cheating', 'other') then raise exception 'Geçersiz sebep'; end if;
  if not exists(select 1 from emu_aa.room_players where room_id = p_room and user_id = uid) then
    raise exception 'Bu odanın üyesi değilsin';
  end if;
  select nickname into v_nick from emu_aa.room_players where room_id = p_room and user_id = p_user;
  if v_nick is null then
    -- Maç sırasında lobiden ayrılmış olabilir: takma adı maç kaydından al.
    select e->>'nickname' into v_nick
      from emu_aa.rooms r join emu_aa.matches m on m.id = r.match_id,
           jsonb_array_elements(m.players) e
     where r.id = p_room and (e->>'user')::uuid = p_user;
  end if;
  if v_nick is null then raise exception 'Oyuncu bulunamadı'; end if;
  select code into v_code from emu_aa.rooms where id = p_room;
  insert into emu_aa.reports(room_id, room_code, reporter, reported, reported_nickname, reason)
    values (p_room, v_code, uid, p_user, v_nick, p_reason)
    on conflict (reporter, reported, room_id) do nothing;
end $$;

create or replace function emu_aa.kick_player(p_room uuid, p_user uuid)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare r emu_aa.rooms;
begin
  select * into r from emu_aa.rooms where id = p_room for update;
  if not found then raise exception 'Oda bulunamadı'; end if;
  if r.host is distinct from auth.uid() then raise exception 'Yalnızca oda sahibi çıkarabilir'; end if;
  if r.status <> 'lobby' then raise exception 'Maç başladıktan sonra oyuncu çıkarılamaz'; end if;
  if p_user = r.host then raise exception 'Kendini çıkaramazsın'; end if;
  delete from emu_aa.room_players where room_id = p_room and user_id = p_user;
  insert into emu_aa.room_bans(room_id, user_id) values (p_room, p_user) on conflict do nothing;
  update emu_aa.rooms set updated_at = now() where id = p_room;
  return emu_aa._room_json(p_room);
end $$;

-- 3) join_room: çıkarılan oyuncu aynı odaya giremez.
create or replace function emu_aa.join_room(p_code text, p_nickname text)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare r emu_aa.rooms; uid uuid := auth.uid(); n int;
begin
  if uid is null then raise exception 'Oturum gerekli'; end if;
  select * into r from emu_aa.rooms where code = upper(trim(p_code)) for update;
  if not found then raise exception 'Oda bulunamadı'; end if;
  if exists(select 1 from emu_aa.room_bans where room_id = r.id and user_id = uid) then
    raise exception 'Bu odaya katılamazsın';
  end if;
  if exists(select 1 from emu_aa.room_players where room_id = r.id and user_id = uid) then
    update emu_aa.room_players set last_seen = now() where room_id = r.id and user_id = uid;
    return emu_aa._room_json(r.id);      -- yeniden bağlanma
  end if;
  if r.status <> 'lobby' then raise exception 'Maç başlamış'; end if;
  select count(*) into n from emu_aa.room_players where room_id = r.id;
  if n >= r.max_players then raise exception 'Oda dolu'; end if;
  insert into emu_aa.room_players(room_id, user_id, nickname)
    values (r.id, uid, left(trim(p_nickname), 24));
  update emu_aa.rooms set updated_at = now() where id = r.id;
  return emu_aa._room_json(r.id);
end $$;

revoke all on function emu_aa.report_player(uuid, uuid, text) from public, anon;
grant execute on function emu_aa.report_player(uuid, uuid, text) to authenticated;
revoke all on function emu_aa.kick_player(uuid, uuid) from public, anon;
grant execute on function emu_aa.kick_player(uuid, uuid) to authenticated;

-- 4) Veri silme ve saklama süreleri şikâyetleri de kapsar.
create or replace function emu_aa.delete_my_data()
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not_authenticated';
  end if;
  delete from emu_aa.rooms
   where host = uid
      or id in (select room_id from emu_aa.room_players where user_id = uid);
  delete from emu_aa.room_players where user_id = uid;
  delete from emu_aa.match_actions where user_id = uid;
  delete from emu_aa.reports where reporter = uid;
  delete from emu_aa.room_bans where user_id = uid;
  delete from auth.users where id = uid;
end $$;

create or replace function emu_aa.cleanup_old_data()
returns void language plpgsql security definer set search_path = emu_aa, public as $$
begin
  delete from emu_aa.rooms where created_at < now() - interval '30 days';
  delete from emu_aa.judge_cache where created_at < now() - interval '30 days';
  delete from emu_aa.reports where created_at < now() - interval '30 days';
  delete from auth.users
   where is_anonymous
     and coalesce(last_sign_in_at, created_at) < now() - interval '30 days';
end $$;
