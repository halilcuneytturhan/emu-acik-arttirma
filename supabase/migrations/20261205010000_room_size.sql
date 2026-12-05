-- Oda boyutu: oda sahibi toplam oyuncu sayısını (2-4) kurulumda seçer.
alter table emu_aa.rooms add column if not exists max_players int not null default 4
  check (max_players between 2 and 4);

create or replace function emu_aa._room_json(p_room uuid) returns jsonb
language sql stable security definer set search_path = emu_aa, public as $$
  select jsonb_build_object(
    'id', r.id, 'code', r.code, 'host', r.host, 'categoryId', r.category_id,
    'mode', r.mode, 'status', r.status, 'matchId', r.match_id, 'maxPlayers', r.max_players,
    'players', coalesce((select jsonb_agg(jsonb_build_object(
        'user', p.user_id, 'nickname', p.nickname, 'ready', p.ready,
        'lastSeen', p.last_seen) order by p.joined_at)
      from emu_aa.room_players p where p.room_id = r.id), '[]'))
  from emu_aa.rooms r where r.id = p_room;
$$;

create or replace function emu_aa.create_room(p_nickname text, p_category text, p_mode text, p_max_players int)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare v jsonb;
begin
  if p_max_players is null or p_max_players not between 2 and 4 then
    raise exception 'Oyuncu sayısı 2 ile 4 arasında olmalı';
  end if;
  v := emu_aa.create_room(p_nickname, p_category, p_mode);
  update emu_aa.rooms set max_players = p_max_players where id = (v->>'id')::uuid;
  return emu_aa._room_json((v->>'id')::uuid);
end $$;

create or replace function emu_aa.join_room(p_code text, p_nickname text)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare r emu_aa.rooms; uid uuid := auth.uid(); n int;
begin
  if uid is null then raise exception 'Oturum gerekli'; end if;
  select * into r from emu_aa.rooms where code = upper(trim(p_code)) for update;
  if not found then raise exception 'Oda bulunamadı'; end if;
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

revoke all on function emu_aa.create_room(text, text, text, int) from public, anon;
grant execute on function emu_aa.create_room(text, text, text, int) to authenticated;
