-- 1.0.4 App Store'da GORUNUNCE calistir, once degil.
begin;

-- Çevrimiçi "Rakip bul" artık bot koymaz: maç yalnız gerçek oyuncularla başlar.
--  * Süre dolunca odada en az 2 kişi varsa gelenlerle başlar (4 kişilik odada
--    2 kişi varsa 2 kişilik maç olur).
--  * Tek kişi varsa süre yenilenir, rakip aranmaya devam eder.
--  * Bekleyen odalar 3 dakikadan sonra da bulunur; içinde kimse kalmamış
--    odaya ise girilmez.
-- 20270111000000_emu_characters.sql dosyasından SONRA çalıştır. Tekrar
-- çalıştırmak zararsızdır.

create or replace function emu_aa._begin_quick(p_room uuid)
returns uuid language plpgsql security definer set search_path = emu_aa, public as $$
declare
  r emu_aa.rooms; humans int; total int; m emu_aa.matches; v_lots text[]; v_players jsonb;
begin
  select * into r from emu_aa.rooms where id = p_room for update;
  if r.status <> 'lobby' then return r.match_id; end if;
  delete from emu_aa.room_players p where p.room_id = p_room and not emu_aa._present(p);
  select count(*) into humans from emu_aa.room_players where room_id = p_room;
  if humans = 0 then
    delete from emu_aa.rooms where id = p_room;
    return null;
  end if;
  -- Tek kişi: bot gelmez, rakip aranmaya devam eder.
  if humans < 2 then
    update emu_aa.rooms set fill_at = now() + interval '25 seconds', updated_at = now() where id = p_room;
    return null;
  end if;
  total := humans;
  v_lots := emu_aa._pick_lots(r.category_id, total);
  if coalesce(array_length(v_lots, 1), 0) < total * 5 then raise exception 'Kategori havuzu yetersiz'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('seat', seat - 1, 'user', user_id, 'nickname', nickname,
                                               'budget', 20, 'picks', '[]'::jsonb, 'prices', '[]'::jsonb)
                            order by seat), '[]'::jsonb)
    into v_players
    from (select user_id, nickname, row_number() over (order by joined_at) seat
          from emu_aa.room_players where room_id = p_room) s;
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

create or replace function emu_aa.quick_match(p_nickname text, p_mode text, p_size int)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid(); r emu_aa.rooms; n int; v_cat text; v jsonb; v_mode text := coalesce(p_mode, 'normal'); v_size int;
begin
  if uid is null then raise exception 'Oturum gerekli'; end if;
  if v_mode not in ('normal', 'mystery') then raise exception 'Geçersiz mod'; end if;
  if p_size is not null and p_size not between 2 and 4 then raise exception 'Geçersiz oda boyutu'; end if;
  if char_length(trim(coalesce(p_nickname, ''))) = 0 then raise exception 'Takma ad gerekli'; end if;
  perform emu_aa._check_cooldown(uid);

  -- Zaten bekleyen bir eşleşmen varsa ona dön.
  select r2.* into r from emu_aa.rooms r2
    join emu_aa.room_players p on p.room_id = r2.id and p.user_id = uid
    where r2.is_public and r2.status = 'lobby' limit 1;
  if found then
    update emu_aa.room_players set last_seen = now() where room_id = r.id and user_id = uid;
    return emu_aa._room_json(r.id);
  end if;

  -- Bekleyen, yeri olan herkese açık oda (en eski önce).
  select r2.* into r from emu_aa.rooms r2
    where r2.is_public and r2.status = 'lobby' and r2.mode = v_mode
      -- Bekleyen gerçekten orada mı (terk edilmiş odaya girilmesin).
      and exists (select 1 from emu_aa.room_players p where p.room_id = r2.id and emu_aa._present(p))
      and (p_size is null or r2.max_players = p_size)
      and (select count(*) from emu_aa.room_players p where p.room_id = r2.id and emu_aa._present(p)) < r2.max_players
      and not exists(select 1 from emu_aa.room_bans b where b.room_id = r2.id and b.user_id = uid)
    -- Rastgelede en dolu (en az eksiği kalan) oda önce: maç en çabuk başlar.
    order by r2.max_players - (select count(*) from emu_aa.room_players p where p.room_id = r2.id and emu_aa._present(p)), r2.created_at
    limit 1
    for update skip locked;
  if found then
    delete from emu_aa.room_players p where p.room_id = r.id and not emu_aa._present(p);
    insert into emu_aa.room_players(room_id, user_id, nickname, ready)
      values (r.id, uid, left(trim(p_nickname), 24), true);
    update emu_aa.rooms set updated_at = now() where id = r.id;
    select count(*) into n from emu_aa.room_players where room_id = r.id;
    if r.fill_at is not null and n >= r.max_players then
      perform emu_aa._begin_quick(r.id);
    end if;
    return emu_aa._room_json(r.id);
  end if;

  -- Yoksa yeni eşleşme odası: rastgele kategori, seçilen boyutta (rastgelede 2-4), 25 sn bekleme.
  select c.id into v_cat from emu_aa.catalog_categories c
    where (select count(*) from emu_aa.catalog_items i where i.category_id = c.id) >= 20
      -- Eski sürümler bu kategorileri tanımaz; rastgele eşleşmede çıkmasınlar.
      and c.id not in ('turkish_rappers', 'foreign_rappers', 'console_games', 'mobile_games', 'emu_characters')
    order by random() limit 1;
  if v_cat is null then raise exception 'Kategori bulunamadı'; end if;
  v_size := coalesce(p_size, 2 + floor(random() * 3)::int);
  v := emu_aa.create_room(p_nickname, v_cat, v_mode, v_size);
  update emu_aa.rooms set is_public = true, fill_at = now() + interval '25 seconds'
    where id = (v->>'id')::uuid;
  update emu_aa.room_players set ready = true where room_id = (v->>'id')::uuid;
  return emu_aa._room_json((v->>'id')::uuid);
end $$;

revoke all on function emu_aa.quick_match(text, text, int) from public, anon;
grant execute on function emu_aa.quick_match(text, text, int) to authenticated;


update emu_aa.app_release set latest_level = 6;

commit;
