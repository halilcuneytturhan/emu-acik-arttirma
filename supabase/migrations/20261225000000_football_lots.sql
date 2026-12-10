-- Futbol kategorilerinde açık artırmaya çıkan oyuncular mevkiye göre seçilir:
-- her oyuncu başına 1 kaleci, 1 defans, 2 orta saha/kanat, 1 forvet (1-2-1 elmas).
-- Böylece 2 kişilik maçta kesin 2 kaleci ve 2 defans çıkar. Bir mevkide yeterli
-- oyuncu yoksa eksik kalan yer kategoriden rastgele doldurulur. Futbol dışı
-- kategoriler eskisi gibi tamamen rastgeledir.
create or replace function emu_aa._pick_lots(p_cat text, p_players int)
returns text[] language plpgsql security definer set search_path = emu_aa, public as $$
declare
  need int := p_players * 5;
  v text[] := '{}';
  more text[];
  g record;
begin
  if (select count(*) from emu_aa.catalog_items
      where category_id = p_cat and role in ('GK', 'CB', 'FB', 'DM', 'CM', 'AM', 'W', 'FW')) >= need then
    for g in
      select * from (values
        (array['GK'], 1), (array['CB', 'FB'], 1), (array['DM', 'CM', 'AM', 'W'], 2), (array['FW'], 1)
      ) t(roles, per)
    loop
      select coalesce(array_agg(id), '{}') into more from (
        select id from emu_aa.catalog_items
        where category_id = p_cat and role = any(g.roles) and not (id = any(v))
        order by random() limit g.per * p_players) x;
      v := v || more;
    end loop;
  end if;
  select coalesce(array_agg(id), '{}') into more from (
    select id from emu_aa.catalog_items
    where category_id = p_cat and not (id = any(v))
    order by random() limit greatest(0, need - coalesce(array_length(v, 1), 0))) x;
  v := v || more;
  -- Sıra karışık: kaleciler hep başta gelmesin.
  select array_agg(x order by random()) into v from unnest(v) x;
  return v;
end;
$$;

revoke all on function emu_aa._pick_lots(text, int) from public, anon, authenticated;

create or replace function emu_aa._begin_match(p_room uuid, p_grace int)
returns uuid language plpgsql security definer set search_path = emu_aa, public as $$
declare
  r emu_aa.rooms; n int; m emu_aa.matches; v_lots text[]; v_players jsonb;
begin
  select * into r from emu_aa.rooms where id = p_room;
  select count(*) into n from emu_aa.room_players where room_id = p_room;
  if n < 2 then raise exception 'En az 2 oyuncu gerekli'; end if;
  v_lots := emu_aa._pick_lots(r.category_id, n);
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

create or replace function emu_aa._begin_quick(p_room uuid)
returns uuid language plpgsql security definer set search_path = emu_aa, public as $$
declare
  r emu_aa.rooms; humans int; total int; m emu_aa.matches; v_lots text[]; v_players jsonb;
  names text[] := array['Bot Deniz', 'Bot Selin', 'Bot Ece', 'Bot Kerem', 'Bot Mira', 'Bot Arda'];
  k int; off int := floor(random() * 6)::int;
begin
  select * into r from emu_aa.rooms where id = p_room for update;
  if r.status <> 'lobby' then return r.match_id; end if;
  delete from emu_aa.room_players p where p.room_id = p_room and not emu_aa._present(p);
  select count(*) into humans from emu_aa.room_players where room_id = p_room;
  if humans = 0 then
    delete from emu_aa.rooms where id = p_room;
    return null;
  end if;
  total := greatest(r.max_players, 2);
  v_lots := emu_aa._pick_lots(r.category_id, total);
  if coalesce(array_length(v_lots, 1), 0) < total * 5 then raise exception 'Kategori havuzu yetersiz'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('seat', seat - 1, 'user', user_id, 'nickname', nickname,
                                               'budget', 20, 'picks', '[]'::jsonb, 'prices', '[]'::jsonb)
                            order by seat), '[]'::jsonb)
    into v_players
    from (select user_id, nickname, row_number() over (order by joined_at) seat
          from emu_aa.room_players where room_id = p_room) s;
  for k in humans..total - 1 loop
    v_players := v_players || jsonb_build_array(jsonb_build_object(
      'seat', k, 'user', null, 'bot', true, 'nickname', names[1 + (off + k) % 6],
      'budget', 20, 'picks', '[]'::jsonb, 'prices', '[]'::jsonb));
  end loop;
  insert into emu_aa.matches(room_id, category_id, mode, player_count, players, total_lots)
    values (p_room, r.category_id, r.mode, total, v_players, total * 5) returning * into m;
  insert into emu_aa.match_secrets(match_id, lots) values (m.id, v_lots);
  m := emu_aa._open_lot(m);
  if m.deadline is not null then m.deadline := m.deadline + interval '4 seconds'; end if;
  m.version := -1;
  perform emu_aa._save(m);
  update emu_aa.rooms set status = 'playing', match_id = m.id, updated_at = now() where id = p_room;
  update emu_aa.room_players set ready = true, left_match = false, rematch_vote = false, last_seen = now()
    where room_id = p_room;
  return m.id;
end $$;
