-- Sunucuda eksik kalan SQL'ler (2026-12-27). Supabase > SQL Editor'e tamamını
-- yapıştır, bir kez çalıştır. Hata olursa hiçbiri uygulanmaz; tekrar çalıştırmak zararsızdır.
begin;

-- ====================================================================
-- 1) 20261229 oda kategorisi (yalnız update_room; kurulu olduğu dışarıdan doğrulanamadı, tekrar çalışması zararsız)
-- ====================================================================
create or replace function emu_aa.update_room(p_room uuid, p_category text, p_mode text)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare r emu_aa.rooms;
begin
  select * into r from emu_aa.rooms where id = p_room for update;
  if not found then raise exception 'Oda bulunamadı'; end if;
  if r.host is distinct from auth.uid() then raise exception 'Yalnızca oda sahibi değiştirebilir'; end if;
  if r.status = 'playing' then raise exception 'Maç sürerken kategori değişmez'; end if;
  if p_mode not in ('normal', 'mystery') then raise exception 'Geçersiz mod'; end if;
  if not exists(select 1 from emu_aa.catalog_categories where id = p_category) then
    raise exception 'Kategori bulunamadı';
  end if;
  update emu_aa.rooms set category_id = p_category, mode = p_mode, updated_at = now() where id = p_room;
  -- Ayarlar değişince hazır durumları ve tekrar oyna oyları sıfırlanır.
  update emu_aa.room_players set ready = false where room_id = p_room and user_id <> r.host;
  update emu_aa.room_players set rematch_vote = false where room_id = p_room;
  return emu_aa._room_json(p_room);
end $$;

-- ====================================================================
-- 2) 20261230 lobide "Arkadaş ekle"
-- ====================================================================
-- Lobide oyuncuya dokunup "Arkadaş ekle": takma ad yerine oyuncunun kimliğiyle
-- istek gönderir. Aynı adı kullanan başka biri yanlışlıkla eklenmez; karşı
-- tarafın arkadaş profili yoksa odadaki adıyla (boşsa kısa bir ekle) açılır.
-- Yalnız aynı odadaki oyuncuya gönderilebilir.

create or replace function emu_aa.friend_request_user(p_user uuid, p_room uuid)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  st text;
  nick text;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if p_user is null or p_user = uid then raise exception 'self'; end if;
  if not exists (select 1 from emu_aa.room_players where room_id = p_room and user_id = uid)
     or not exists (select 1 from emu_aa.room_players where room_id = p_room and user_id = p_user) then
    raise exception 'not_in_room';
  end if;
  -- İki tarafın da arkadaş listesinde görünecek bir adı olsun.
  foreach nick in array array[uid::text, p_user::text] loop
    if not exists (select 1 from emu_aa.player_profiles where user_id = nick::uuid) then
      select left(btrim(nickname), 18) into st from emu_aa.room_players where room_id = p_room and user_id = nick::uuid;
      if char_length(coalesce(st, '')) < 2 then st := 'Oyuncu'; end if;
      if exists (select 1 from emu_aa.player_profiles where lower(nickname) = lower(st)) then
        st := left(st, 13) || '#' || left(replace(nick, '-', ''), 4);
      end if;
      insert into emu_aa.player_profiles (user_id, nickname) values (nick::uuid, st) on conflict do nothing;
    end if;
  end loop;
  st := null;
  select status into st from emu_aa.friend_links where a = uid and b = p_user;
  if st is not null then return jsonb_build_object('status', 'already'); end if;
  select status into st from emu_aa.friend_links where a = p_user and b = uid;
  if st = 'accepted' then return jsonb_build_object('status', 'already'); end if;
  if st = 'pending' then
    update emu_aa.friend_links set status = 'accepted' where a = p_user and b = uid;
    return jsonb_build_object('status', 'accepted');
  end if;
  if (select count(*) from emu_aa.friend_links where a = uid and status = 'pending') >= 30 then
    raise exception 'too_many_requests';
  end if;
  if (select count(*) from emu_aa.friend_links where (a = uid or b = uid) and status = 'accepted') >= 200 then
    raise exception 'too_many_friends';
  end if;
  insert into emu_aa.friend_links (a, b) values (uid, p_user);
  return jsonb_build_object('status', 'sent');
end $$;

revoke all on function emu_aa.friend_request_user(uuid, uuid) from public, anon;
grant execute on function emu_aa.friend_request_user(uuid, uuid) to authenticated;

-- ====================================================================
-- 3) 20270104 seçilen karakter + oda kartları
-- ====================================================================
-- Oyuncunun seçtiği karakter: odadaki herkes aynı karakteri görsün.
-- Önceden her istemci diğer oyuncuların karakterini adlarından tahmin ediyordu;
-- bu yüzden iki telefonda aynı oyuncu farklı karakterle görünüyordu.

alter table emu_aa.player_cosmetics add column if not exists character text;

create or replace function emu_aa.set_character(p_character text)
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then raise exception 'Oturum yok'; end if;
  if coalesce(p_character, '') !~ '^[a-z0-9_]{1,40}$' then raise exception 'Geçersiz karakter'; end if;
  insert into emu_aa.player_cosmetics(user_id, character, updated_at)
    values (uid, p_character, now())
  on conflict (user_id) do update set character = excluded.character, updated_at = now();
end $$;

revoke all on function emu_aa.set_character(text) from public, anon;
grant execute on function emu_aa.set_character(text) to authenticated;

-- Oyuncu kartlarına karakter eklenir (yalnız aynı odadakiler görür).
create or replace function emu_aa.room_cards(p_room uuid)
returns jsonb language sql stable security definer set search_path = emu_aa, public as $$
  select case when not exists (
      select 1 from emu_aa.room_players me where me.room_id = p_room and me.user_id = auth.uid())
    then jsonb_build_object('cards', '[]'::jsonb)
    else jsonb_build_object('cards', coalesce((
      select jsonb_agg(jsonb_build_object(
        'user', rp.user_id, 'rank', coalesce(pc.rank, 0), 'pro', coalesce(pc.pro, false),
        'character', pc.character))
      from emu_aa.room_players rp
      left join emu_aa.player_cosmetics pc on pc.user_id = rp.user_id
      where rp.room_id = p_room), '[]'::jsonb))
  end;
$$;

revoke all on function emu_aa.room_cards(uuid) from public, anon;
grant execute on function emu_aa.room_cards(uuid) to authenticated;

-- Klan üyeleri ve arkadaş listesi için: verilen oyuncuların seçtiği karakter.
-- Karakter herkese açık bir görünüm bilgisidir; en çok 60 oyuncu sorulur.
create or replace function emu_aa.player_characters(p_users uuid[])
returns jsonb language sql stable security definer set search_path = emu_aa, public as $$
  select case when auth.uid() is null or coalesce(array_length(p_users, 1), 0) > 60
    then '{}'::jsonb
    else coalesce((
      select jsonb_object_agg(pc.user_id::text, pc.character)
      from emu_aa.player_cosmetics pc
      where pc.user_id = any(p_users) and pc.character is not null), '{}'::jsonb)
  end;
$$;

revoke all on function emu_aa.player_characters(uuid[]) from public, anon;
grant execute on function emu_aa.player_characters(uuid[]) to authenticated;

-- ====================================================================
-- 4) 20270109 uzaktan fotoğraf kapatma
-- ====================================================================
-- Uzaktan fotoğraf kapatma: ihlal bildirimi gelince fotoğraf, yeni sürüm
-- beklemeden (1.0.3 ve sonrası) baş harfli karta döner. Bir kez çalıştırılır.
--
-- Kapatmak:  insert into emu_aa.photo_blocks(key, note) values ('lionel_messi', 'e-posta 3 Ocak');
-- Kategori:  insert into emu_aa.photo_blocks(key, note) values ('football_legends.*', 'Apple');
-- Geri açmak: delete from emu_aa.photo_blocks where key = 'lionel_messi';
create table if not exists emu_aa.photo_blocks (
  key text primary key check (key ~ '^[a-z0-9_]+(\.([a-z0-9_]+|\*))?$'),
  note text not null default '',
  created_at timestamptz not null default now()
);
alter table emu_aa.photo_blocks enable row level security;
revoke all on emu_aa.photo_blocks from public, anon, authenticated;

-- Yalnız anahtarlar döner, not dönmez. Hiç online oynamayanlar (oturumsuz, anon)
-- da okuyabilsin diye public şemasındadır; emu_aa şeması anon'a kapalı kalır.
create or replace function public.emu_aa_photo_blocks()
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(b.key order by b.key), '[]'::jsonb) from emu_aa.photo_blocks b;
$$;
revoke all on function public.emu_aa_photo_blocks() from public;
grant execute on function public.emu_aa_photo_blocks() to anon, authenticated;

-- ====================================================================
-- 5) Katalog düzeltmeleri (2026-12-22): kuş adları ve çift kayıtlar
-- ====================================================================
update emu_aa.catalog_items set name = 'Gezgin doğan', description = 'Dalışta en hızlı canlı.', hint = 'Avına dalış yaparken inanılmaz hızlara ulaşan bir yırtıcı kuş.' where id = 'fastest_animals.alaca_dogan';
update emu_aa.catalog_items set name = 'Ebabil', description = 'Havada çok hızlı uçan kuş.', hint = 'Hayatının büyük kısmını havada geçiren hızlı küçük bir kuş.' where id = 'fastest_animals.kara_surmeli_ebabil';
update emu_aa.catalog_items set name = 'Gezgin doğan', description = 'Dalış rekortmeni.', hint = 'Dalış sırasında dünyanın en hızlı hayvanı olan yırtıcı.' where id = 'sky_rulers.alaca_dogan';
update emu_aa.catalog_items set name = 'Ebabil', description = 'Havada yaşayan kuş.', hint = 'Aylarca hiç konmadan uçabildiği bilinen küçük bir kuş.' where id = 'sky_rulers.kara_surmeli';
update emu_aa.catalog_items set name = 'Balaban', description = 'Hızlı av doğanı.', hint = 'Avcılıkta eğitilen, açık arazide hızlı bir doğan.' where id = 'sky_rulers.balaban_kizil_sahin';
update emu_aa.catalog_items set name = 'Kerkenez', description = 'Havada asılı kalarak avlanır.', hint = 'Tarlaların üstünde "çırpınarak" duran küçük doğan.' where id = 'sky_rulers.bayagi_sahin_kerkenez';
update emu_aa.catalog_items set name = 'Kar baykuşu', description = 'Beyaz tüylü kutup baykuşu.', hint = 'Tundrada gündüz de avlanan beyaz baykuş.' where id = 'sky_rulers.dogu_baykusu_kar_baykusu';
-- Çift kayıtlar: yeni maçlarda dağıtılmaz.
delete from emu_aa.catalog_items where id in ('strongest_animals.ayi_baligi_mors', 'volleyball_stars.sergio_dutra_serginho');

-- ====================================================================
-- 6) 1.0.3 yayında (2026-12-25): eski sürümlere güncelleme uyarısı
-- ====================================================================
update emu_aa.app_release set latest_level = 4 where latest_level < 4;

commit;
notify pgrst, 'reload schema';

-- Sonuç satırında hepsi true, latest_level 4 olmalı.
select
  to_regprocedure('emu_aa.friend_request_user(uuid, uuid)') is not null as arkadas_ekle,
  to_regprocedure('emu_aa.set_character(text)') is not null as karakter,
  to_regprocedure('emu_aa.room_cards(uuid)') is not null as oda_kartlari,
  to_regprocedure('public.emu_aa_photo_blocks()') is not null as foto_kapatma,
  (select latest_level from emu_aa.app_release where id = 1) as latest_level;
