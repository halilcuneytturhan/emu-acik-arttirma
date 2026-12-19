-- Arkadaş odalarında "Kur ve oyna" (ve gizemli kur ve oyna) modu.
-- mode (normal/gizemli) aynen kalır; yanına oyun biçimi eklenir:
--   list  = NORMAL / GİZEMLİ: uyum ve maç yok, sonuç doğrudan yapay zekâdan
--   build = KUR VE OYNA: kadro dizilişi, uyum ve karşılaşma sayılır
alter table emu_aa.rooms add column if not exists style text not null default 'list'
  check (style in ('list', 'build'));
alter table emu_aa.matches add column if not exists style text not null default 'list'
  check (style in ('list', 'build'));

-- Maç hangi fonksiyonla açılırsa açılsın odanın biçimini alır.
create or replace function emu_aa._match_style() returns trigger
language plpgsql security definer set search_path = emu_aa, public as $$
begin
  if new.room_id is not null then
    select coalesce(r.style, 'list') into new.style from emu_aa.rooms r where r.id = new.room_id;
    new.style := coalesce(new.style, 'list');
  end if;
  return new;
end $$;

drop trigger if exists matches_style on emu_aa.matches;
create trigger matches_style before insert on emu_aa.matches
  for each row execute function emu_aa._match_style();

-- Oda sahibi biçimi seçer (lobide ya da maç bitince).
create or replace function emu_aa.set_room_style(p_room uuid, p_style text)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare r emu_aa.rooms;
begin
  select * into r from emu_aa.rooms where id = p_room for update;
  if not found then raise exception 'Oda bulunamadı'; end if;
  if r.host is distinct from auth.uid() then raise exception 'Yalnızca oda sahibi değiştirebilir'; end if;
  if r.status = 'playing' then raise exception 'Maç sürerken mod değişmez'; end if;
  if p_style not in ('list', 'build') then raise exception 'Geçersiz mod'; end if;
  if r.style is distinct from p_style then
    update emu_aa.rooms set style = p_style, updated_at = now() where id = p_room;
    update emu_aa.room_players set ready = false where room_id = p_room and user_id <> r.host;
    update emu_aa.room_players set rematch_vote = false where room_id = p_room;
  end if;
  return emu_aa._room_json(p_room);
end $$;

revoke all on function emu_aa.set_room_style(uuid, text) from public, anon;
grant execute on function emu_aa.set_room_style(uuid, text) to authenticated;

create or replace function emu_aa._room_json(p_room uuid) returns jsonb
language sql stable security definer set search_path = emu_aa, public as $$
  select jsonb_build_object(
    'id', r.id, 'code', r.code, 'host', r.host, 'categoryId', r.category_id,
    'mode', r.mode, 'style', r.style, 'status', r.status, 'matchId', r.match_id, 'maxPlayers', r.max_players,
    'isPublic', r.is_public, 'fillAt', r.fill_at, 'serverNow', now(),
    'players', coalesce((select jsonb_agg(jsonb_build_object(
        'user', p.user_id, 'nickname', p.nickname, 'ready', p.ready,
        'lastSeen', p.last_seen, 'left', not emu_aa._present(p), 'rematch', p.rematch_vote)
        order by p.joined_at)
      from emu_aa.room_players p where p.room_id = r.id), '[]'))
  from emu_aa.rooms r where r.id = p_room;
$$;

create or replace function emu_aa._public(p_match uuid) returns jsonb
language sql stable security definer set search_path = emu_aa, public as $$
  select jsonb_build_object(
    'id', m.id, 'roomId', m.room_id, 'categoryId', m.category_id, 'mode', m.mode, 'style', m.style,
    'status', m.status, 'players', m.players, 'totalLots', m.total_lots,
    'lotIndex', m.lot_index, 'opener', m.opener, 'price', m.price,
    'highBidder', m.high_bidder, 'passed', to_jsonb(m.passed), 'turn', m.turn,
    'version', m.version, 'lotId', m.lot_id, 'deadline', m.deadline,
    'serverNow', now(), 'currentItem', m.current_item, 'currentHint', m.current_hint,
    'sales', m.sales, 'turnSeconds', m.turn_seconds, 'unsold', to_jsonb(m.unsold),
    'reactions', m.reactions,
    'isPublic', (select r.is_public from emu_aa.rooms r where r.id = m.room_id),
    'roomHost', (select r.host from emu_aa.rooms r where r.id = m.room_id),
    'roomCategory', (select r.category_id from emu_aa.rooms r where r.id = m.room_id),
    'roomMode', (select r.mode from emu_aa.rooms r where r.id = m.room_id),
    'roomStyle', (select r.style from emu_aa.rooms r where r.id = m.room_id),
    'cosmetics', coalesce((
      select jsonb_agg(jsonb_build_object(
        'seat', (pl->>'seat')::int, 'currency', pc.currency, 'rank', pc.rank, 'pro', pc.pro))
      from jsonb_array_elements(m.players) pl
      join emu_aa.player_cosmetics pc on pc.user_id = (pl->>'user')::uuid
      where coalesce((pl->>'bot')::boolean, false) = false), '[]'::jsonb),
    'left', coalesce((
      select jsonb_agg((pl->>'seat')::int)
      from jsonb_array_elements(m.players) pl
      left join emu_aa.room_players rp
        on rp.room_id = m.room_id and rp.user_id = (pl->>'user')::uuid
      where coalesce((pl->>'bot')::boolean, false) = false
        and (rp.user_id is null or not emu_aa._present(rp))), '[]'::jsonb),
    'rematch', coalesce((
      select jsonb_agg((pl->>'seat')::int)
      from jsonb_array_elements(m.players) pl
      join emu_aa.room_players rp
        on rp.room_id = m.room_id and rp.user_id = (pl->>'user')::uuid
      where rp.rematch_vote and emu_aa._present(rp)), '[]'::jsonb),
    'nextMatch', (select r.match_id from emu_aa.rooms r
                  where r.id = m.room_id and r.match_id is distinct from m.id))
  from emu_aa.matches m where m.id = p_match;
$$;
