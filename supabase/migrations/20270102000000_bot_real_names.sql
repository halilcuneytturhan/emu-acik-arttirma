-- Hızlı maçta boş koltuklara gelen botlar artık "Bot Deniz" gibi değil,
-- gerçek oyuncu adı gibi görünür (kerem_34, Selin.72, ardaTR…). Kayıtlı bir
-- oyuncunun adıyla ya da maçtaki başka bir adla çakışan ad verilmez.

create or replace function emu_aa._begin_quick(p_room uuid)
returns uuid language plpgsql security definer set search_path = emu_aa, public as $$
declare
  r emu_aa.rooms; humans int; total int; m emu_aa.matches; v_lots text[]; v_players jsonb;
  k int; nick text; tries int;
  -- Botlar gerçek oyuncu gibi görünür: ad + rastgele ek. Kayıtlı bir oyuncunun
  -- adıyla ya da maçtaki başka birinin adıyla çakışan ad seçilmez.
  first_names text[] := array['deniz', 'selin', 'ece', 'kerem', 'mira', 'arda', 'emre', 'zeynep', 'burak',
    'elif', 'can', 'ayse', 'mert', 'yusuf', 'irem', 'baris', 'cem', 'derya', 'onur', 'ipek', 'kaan', 'melis',
    'tolga', 'nazli', 'ozan', 'seda', 'umut', 'gizem', 'efe', 'ceren', 'alp', 'buse', 'eren', 'damla', 'koray', 'asli'];
  styles text[] := array['%s%s', '%s_%s', '%s.%s', '%sTR', 'the%s', '%s%s', 'x%sx'];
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
    tries := 0;
    loop
      nick := format(styles[1 + floor(random() * array_length(styles, 1))::int],
                     first_names[1 + floor(random() * array_length(first_names, 1))::int],
                     (10 + floor(random() * 90))::int);
      -- İlk harf bazen büyük (Kerem34 / kerem_34 karışık dursun).
      if random() < 0.5 then nick := upper(left(nick, 1)) || substr(nick, 2); end if;
      tries := tries + 1;
      exit when tries > 20 or (
        not exists (select 1 from emu_aa.player_profiles where lower(nickname) = lower(nick))
        and not exists (select 1 from jsonb_array_elements(v_players) x where lower(x->>'nickname') = lower(nick)));
    end loop;
    v_players := v_players || jsonb_build_array(jsonb_build_object(
      'seat', k, 'user', null, 'bot', true, 'nickname', nick,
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
