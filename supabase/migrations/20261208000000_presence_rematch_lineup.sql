-- Oyuncu varlığı ("ayrıldı"), ortak "Tekrar oyna" oylaması, kadro dizilişi
-- ve maç başında 3-2-1 geri sayımı için ilk teklif süresine ek pay.
--
-- Uygulama: Supabase → SQL Editor → bu dosyanın tamamını çalıştır.

alter table emu_aa.room_players add column if not exists left_match boolean not null default false;
alter table emu_aa.room_players add column if not exists rematch_vote boolean not null default false;

-- Oyuncu son 25 saniyede sinyal vermediyse ya da maçtan çıktıysa "ayrıldı" sayılır.
create or replace function emu_aa._present(rp emu_aa.room_players) returns boolean
language sql stable as $$
  select not rp.left_match and rp.last_seen > now() - interval '25 seconds';
$$;

create or replace function emu_aa._room_json(p_room uuid) returns jsonb
language sql stable security definer set search_path = emu_aa, public as $$
  select jsonb_build_object(
    'id', r.id, 'code', r.code, 'host', r.host, 'categoryId', r.category_id,
    'mode', r.mode, 'status', r.status, 'matchId', r.match_id, 'maxPlayers', r.max_players,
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
    'id', m.id, 'roomId', m.room_id, 'categoryId', m.category_id, 'mode', m.mode,
    'status', m.status, 'players', m.players, 'totalLots', m.total_lots,
    'lotIndex', m.lot_index, 'opener', m.opener, 'price', m.price,
    'highBidder', m.high_bidder, 'passed', to_jsonb(m.passed), 'turn', m.turn,
    'version', m.version, 'lotId', m.lot_id, 'deadline', m.deadline,
    'serverNow', now(), 'currentItem', m.current_item, 'currentHint', m.current_hint,
    'sales', m.sales, 'turnSeconds', m.turn_seconds, 'unsold', to_jsonb(m.unsold),
    'left', coalesce((
      select jsonb_agg((pl->>'seat')::int)
      from jsonb_array_elements(m.players) pl
      left join emu_aa.room_players rp
        on rp.room_id = m.room_id and rp.user_id = (pl->>'user')::uuid
      where rp.user_id is null or not emu_aa._present(rp)), '[]'::jsonb),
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

-- Maçı kurar (yetki ve hazır kontrolü çağırandadır). p_grace: ilk teklif
-- süresine eklenen saniye (istemcideki 3-2-1 ve geri sayım için).
create or replace function emu_aa._begin_match(p_room uuid, p_grace int)
returns uuid language plpgsql security definer set search_path = emu_aa, public as $$
declare
  r emu_aa.rooms; n int; m emu_aa.matches; v_lots text[]; v_players jsonb;
begin
  select * into r from emu_aa.rooms where id = p_room;
  select count(*) into n from emu_aa.room_players where room_id = p_room;
  if n < 2 then raise exception 'En az 2 oyuncu gerekli'; end if;
  select array_agg(id) into v_lots from (
    select id from emu_aa.catalog_items where category_id = r.category_id
    order by random() limit n * 5) x;
  if coalesce(array_length(v_lots, 1), 0) < n * 5 then raise exception 'Kategori havuzu yetersiz'; end if;
  select jsonb_agg(jsonb_build_object('seat', seat - 1, 'user', user_id, 'nickname', nickname,
                                      'budget', 20, 'picks', '[]'::jsonb, 'prices', '[]'::jsonb)
                   order by seat)
    into v_players
    from (select user_id, nickname, row_number() over (order by joined_at) seat
          from emu_aa.room_players where room_id = p_room) s;
  insert into emu_aa.matches(room_id, category_id, mode, player_count, players, total_lots)
    values (p_room, r.category_id, r.mode, n, v_players, n * 5) returning * into m;
  insert into emu_aa.match_secrets(match_id, lots) values (m.id, v_lots);
  m := emu_aa._open_lot(m);
  if m.deadline is not null then m.deadline := m.deadline + make_interval(secs => p_grace); end if;
  m.version := -1;   -- _save sürümü 0'a çeker
  perform emu_aa._save(m);
  update emu_aa.rooms set status = 'playing', match_id = m.id, updated_at = now() where id = p_room;
  update emu_aa.room_players set left_match = false, rematch_vote = false, last_seen = now()
    where room_id = p_room;
  return m.id;
end $$;

create or replace function emu_aa.start_match(p_room uuid)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare r emu_aa.rooms; v_id uuid;
begin
  select * into r from emu_aa.rooms where id = p_room for update;
  if not found then raise exception 'Oda bulunamadı'; end if;
  if r.host is distinct from auth.uid() then raise exception 'Yalnızca oda sahibi başlatabilir'; end if;
  if r.status <> 'lobby' then raise exception 'Maç zaten başladı'; end if;
  if exists(select 1 from emu_aa.room_players where room_id = p_room and not ready and user_id <> r.host) then
    raise exception 'Herkes hazır değil';
  end if;
  v_id := emu_aa._begin_match(p_room, 4);
  return emu_aa._public(v_id);
end $$;

-- Uygulama açıkken birkaç saniyede bir: oyuncunun hâlâ orada olduğunu bildirir.
create or replace function emu_aa.heartbeat(p_room uuid)
returns void language sql security definer set search_path = emu_aa, public as $$
  update emu_aa.room_players set last_seen = now(), left_match = false
  where room_id = p_room and user_id = auth.uid();
$$;

-- Maç sırasında ya da sonunda odadan çıkış: koltuk korunur, herkes "ayrıldı" görür.
create or replace function emu_aa.leave_match(p_room uuid)
returns void language sql security definer set search_path = emu_aa, public as $$
  update emu_aa.room_players set left_match = true, rematch_vote = false
  where room_id = p_room and user_id = auth.uid();
$$;

-- Maç sonu "Tekrar oyna": odada kalan herkes basınca yeni maç kendiliğinden başlar.
create or replace function emu_aa.vote_rematch(p_room uuid)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare r emu_aa.rooms; present int; voted int; nxt uuid;
begin
  select * into r from emu_aa.rooms where id = p_room for update;
  if not found then raise exception 'Oda bulunamadı'; end if;
  if not emu_aa.is_member(p_room) then raise exception 'Bu odanın üyesi değilsin'; end if;
  if r.status = 'playing' then return emu_aa._room_json(p_room); end if;
  update emu_aa.room_players set rematch_vote = true, left_match = false, last_seen = now()
    where room_id = p_room and user_id = auth.uid();
  select count(*) filter (where emu_aa._present(p)),
         count(*) filter (where emu_aa._present(p) and p.rematch_vote)
    into present, voted
    from emu_aa.room_players p where p.room_id = p_room;
  if present >= 2 and voted = present then
    delete from emu_aa.room_players p
      where p.room_id = p_room and not (emu_aa._present(p) and p.rematch_vote);
    if not exists(select 1 from emu_aa.room_players where room_id = p_room and user_id = r.host) then
      select user_id into nxt from emu_aa.room_players where room_id = p_room order by joined_at limit 1;
      update emu_aa.rooms set host = nxt where id = p_room;
    end if;
    update emu_aa.room_players set ready = true where room_id = p_room;
    perform emu_aa._begin_match(p_room, 9);
  end if;
  return emu_aa._room_json(p_room);
end $$;

-- Oyuncunun kendi kadro dizilişi: yuva i'de hangi seçimin (picks dizinindeki
-- sıra) durduğu; -1 boş yuva. Yalnızca maç sürerken değiştirilebilir.
create or replace function emu_aa.set_lineup(p_match uuid, p_lineup int[])
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare m emu_aa.matches; seat int; k int;
begin
  select * into m from emu_aa.matches where id = p_match for update;
  if not found then raise exception 'Maç bulunamadı'; end if;
  if m.status <> 'playing' then raise exception 'Maç bitti; diziliş artık değişmez'; end if;
  seat := emu_aa._seat_of(m, auth.uid());
  if seat is null then raise exception 'Bu maçın oyuncusu değilsin'; end if;
  if coalesce(array_length(p_lineup, 1), 0) <> 5 then raise exception 'Geçersiz diziliş'; end if;
  foreach k in array p_lineup loop
    if k is null or k < -1 or k > 4 then raise exception 'Geçersiz diziliş'; end if;
  end loop;
  update emu_aa.matches
    set players = jsonb_set(players, array[seat::text, 'lineup'], to_jsonb(p_lineup)), updated_at = now()
    where id = p_match;
end $$;

revoke all on function emu_aa._begin_match(uuid, int) from public, anon, authenticated;
revoke all on function emu_aa._present(emu_aa.room_players) from public, anon;
revoke all on function emu_aa.leave_match(uuid) from public, anon;
revoke all on function emu_aa.vote_rematch(uuid) from public, anon;
revoke all on function emu_aa.set_lineup(uuid, int[]) from public, anon;
grant execute on function emu_aa.leave_match(uuid) to authenticated;
grant execute on function emu_aa.vote_rematch(uuid) to authenticated;
grant execute on function emu_aa.set_lineup(uuid, int[]) to authenticated;
grant execute on function emu_aa._present(emu_aa.room_players) to authenticated;
