-- Hızlı eşleşmede oda boyutu seçimi: 2, 3 ya da 4 kişilik; boş (null) ise
-- rastgele: yeri olan herhangi bir bekleyen odaya, yoksa rastgele boyutta yeni odaya.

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
      and r2.created_at > now() - interval '3 minutes'
      and (p_size is null or r2.max_players = p_size)
      and (select count(*) from emu_aa.room_players p where p.room_id = r2.id) < r2.max_players
      and not exists(select 1 from emu_aa.room_bans b where b.room_id = r2.id and b.user_id = uid)
    -- Rastgelede en dolu (en az eksiği kalan) oda önce: maç en çabuk başlar.
    order by r2.max_players - (select count(*) from emu_aa.room_players p where p.room_id = r2.id), r2.created_at
    limit 1
    for update skip locked;
  if found then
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
    order by random() limit 1;
  if v_cat is null then raise exception 'Kategori bulunamadı'; end if;
  v_size := coalesce(p_size, 2 + floor(random() * 3)::int);
  v := emu_aa.create_room(p_nickname, v_cat, v_mode, v_size);
  update emu_aa.rooms set is_public = true, fill_at = now() + interval '25 seconds'
    where id = (v->>'id')::uuid;
  update emu_aa.room_players set ready = true where room_id = (v->>'id')::uuid;
  return emu_aa._room_json((v->>'id')::uuid);
end $$;


-- Eski sürümler (oda boyutu göndermeyen) rastgele eşleşir.
create or replace function emu_aa.quick_match(p_nickname text, p_mode text)
returns jsonb language sql security definer set search_path = emu_aa, public as $$
  select emu_aa.quick_match(p_nickname, p_mode, null::int);
$$;

revoke all on function emu_aa.quick_match(text, text, int) from public, anon;
grant execute on function emu_aa.quick_match(text, text, int) to authenticated;
