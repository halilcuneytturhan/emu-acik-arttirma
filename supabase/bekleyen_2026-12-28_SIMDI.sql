-- 1.0.4 icin SIMDI calistir. Supabase > SQL Editor'e tamamini yapistir, Run.
-- Hata olursa hicbiri uygulanmaz; tekrar calistirmak zararsizdir.
begin;

-- Oyuncu kartı: arkadaşa, rakibe ya da sıralamadaki birine dokununca karakteri,
-- seviyesi, karakter kademesi ve bu haftaki sırası görünür.
-- Hepsi zaten herkese açık görünüm / sıralama bilgisidir. Tekrar çalıştırmak zararsızdır.

alter table emu_aa.player_cosmetics add column if not exists char_xp int not null default 0;

-- Seçili karakterin XP'si (Bronz, Gümüş, Altın, Elmas kademesi bundan bulunur).
create or replace function emu_aa.set_char_xp(p_xp int)
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  v int := greatest(0, least(coalesce(p_xp, 0), 1000000));
begin
  if uid is null then raise exception 'Oturum yok'; end if;
  insert into emu_aa.player_cosmetics(user_id, char_xp, updated_at) values (uid, v, now())
  on conflict (user_id) do update set char_xp = excluded.char_xp, updated_at = now();
end $$;
revoke all on function emu_aa.set_char_xp(int) from public, anon;
grant execute on function emu_aa.set_char_xp(int) to authenticated;

create or replace function emu_aa.player_card(p_user uuid)
returns jsonb language sql stable security definer set search_path = emu_aa, public as $$
  with w as (
    select user_id, points, wins, matches, rank() over (order by points desc, updated_at) as r
      from emu_aa.weekly_scores where week = to_char(now(), 'IYYY-IW')
  )
  select case when auth.uid() is null or p_user is null then '{}'::jsonb
    else jsonb_build_object(
      'user', p_user,
      'known', pc.user_id is not null,
      'rank', coalesce(pc.rank, 0),
      'pro', coalesce(pc.pro, false),
      'character', pc.character,
      'charXp', coalesce(pc.char_xp, 0),
      'week', (select jsonb_build_object('r', r, 'points', points, 'wins', wins, 'matches', matches) from w where w.user_id = p_user))
  end
  from (select 1) one left join emu_aa.player_cosmetics pc on pc.user_id = p_user;
$$;
revoke all on function emu_aa.player_card(uuid) from public, anon;
grant execute on function emu_aa.player_card(uuid) to authenticated;

-- Sıralama satırına oyuncu kimliği eklenir: satıra dokununca kartı açılır.
create or replace function emu_aa.weekly_top()
returns jsonb
language sql security definer set search_path = emu_aa, public
as $$
  with w as (
    select name, points, wins, matches, user_id, rank() over (order by points desc, updated_at) as r
      from emu_aa.weekly_scores where week = to_char(now(), 'IYYY-IW')
  )
  select jsonb_build_object(
    'top', coalesce((select jsonb_agg(jsonb_build_object('r', r, 'name', name, 'points', points, 'wins', wins, 'matches', matches, 'me', user_id = auth.uid(), 'user', user_id) order by r)
                       from (select * from w order by r limit 50) t), '[]'::jsonb),
    'me', (select jsonb_build_object('r', r, 'points', points, 'wins', wins, 'matches', matches, 'user', user_id) from w where user_id = auth.uid())
  );
$$;
grant execute on function emu_aa.weekly_top() to authenticated;

-- Çevrimiçi maçı yarıda bırakan bu haftaki puanından 3 kaybeder (sıfırın altına
-- inmez). Oyuncu yalnız kendi puanını düşürebilir.
create or replace function emu_aa.report_leave()
returns void language plpgsql security definer set search_path = emu_aa, public as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  update emu_aa.weekly_scores set points = greatest(0, points - 3), updated_at = now()
   where week = to_char(now(), 'IYYY-IW') and user_id = auth.uid();
end $$;
revoke all on function emu_aa.report_leave() from public, anon;
grant execute on function emu_aa.report_leave() to authenticated;

notify pgrst, 'reload schema';

-- EMU Karakterleri kategorisi (çevrimiçi odalar için).
-- Eski sürümler bu kategoriyi tanımaz: min_level = 6 (lib/app/config.dart) ve
-- hızlı eşleşme rastgele seçmez; oda kurarak oynanır.
-- Supabase > SQL Editor > dosyanın tamamını çalıştır. Tekrar çalıştırmak zararsızdır.

insert into emu_aa.catalog_categories(id, rule_version, data_version, primary_criterion, criteria, meta) values ('emu_characters', 1, '2025.1', 'power', '[{"key": "power", "label": "Güç", "weight": 0.35, "desc": "Vuruşunun sertliği.", "computed": false}, {"key": "speed", "label": "Hız", "weight": 0.2, "desc": "Koşusu ve kaçışı.", "computed": false}, {"key": "defense", "label": "Dayanıklılık", "weight": 0.2, "desc": "Kaç darbeye dayandığı.", "computed": false}, {"key": "balance", "label": "Takım uyumu", "weight": 0.25, "desc": "Farklı rollerin bir arada olması.", "computed": true}]'::jsonb, '{"title": "EMU Karakterleri", "group": "Kahramanlar ve Güçler", "arena": "wild", "goal": "Bulutların üstündeki adada kapışacak beş karakterlik takımını kur.", "assumptions": "Puanlar yalnız bu oyun içindir; karakterin mağazadaki fiyatı gücünü etkilemez.", "season": null, "dataUpdated": null}'::jsonb) on conflict (id) do update set rule_version = excluded.rule_version, data_version = excluded.data_version, primary_criterion = excluded.primary_criterion, criteria = excluded.criteria, meta = excluded.meta;
update emu_aa.catalog_categories set min_level = 6 where id = 'emu_characters';
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.pamuk', 'emu_characters', 'Pamuk', 'Göz açıp kapayana kadar yanında biten tavşan.', 'Uzun kulaklı, bembeyaz bir zıplama ustası.', 'Hızlı', '{"power": 7, "speed": 10, "defense": 6}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.tarcin', 'emu_characters', 'Tarçın', 'Kucağına aldığını kolay bırakmayan ayı.', 'Bal rengi, kalın tüylü ve çok sağlam bir dost.', 'Dayanıklı', '{"power": 8, "speed": 4, "defense": 10}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.mirnav', 'emu_characters', 'Mırnav', 'Sessizce yaklaşıp pati üstüne pati atan kedi.', 'Gri tüylü, bıyıklı ve çok çevik.', 'Hızlı', '{"power": 8, "speed": 9, "defense": 5}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.vak', 'emu_characters', 'Vak', 'Bağırınca rakibi yerinde donduran civciv.', 'Sarı, minik ama sesi kocaman bir kuş.', 'Destek', '{"power": 5, "speed": 7, "defense": 6}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.vrak', 'emu_characters', 'Vrak', 'Göğe sıçrayıp rakibinin üstüne inen kurbağa.', 'Yeşil, göletten gelen bir atlama şampiyonu.', 'Vurucu', '{"power": 8, "speed": 8, "defense": 6}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.kizil', 'emu_characters', 'Kızıl', 'Kurnaz bakışıyla rakibini şaşırtan tilki.', 'Turuncu tüylü, sivri kulaklı orman kurnazı.', 'Hızlı', '{"power": 7, "speed": 9, "defense": 5}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.zibo', 'emu_characters', 'Zibo', 'Antenlerinden ışın yollayan uzaylı.', 'Turkuaz renkli, başka gezegenden bir misafir.', 'Büyücü', '{"power": 8, "speed": 6, "defense": 5}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.bip', 'emu_characters', 'Bip', 'Metal gövdesi kolay kolay çizilmeyen robot.', 'Pille çalışan, köşeli gözlü demir dost.', 'Dayanıklı', '{"power": 6, "speed": 5, "defense": 9}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.roket', 'emu_characters', 'Roket', 'Havalanıp tepeden çakılan astronot.', 'Cam başlığıyla yıldızların arasında gezer.', 'Vurucu', '{"power": 9, "speed": 8, "defense": 5}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.kral', 'emu_characters', 'Kral Emu', 'Tek adımıyla yeri titreten taçlı hükümdar.', 'Altın sarısı, başında tacıyla dolaşan soylu.', 'Vurucu', '{"power": 9, "speed": 5, "defense": 9}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.gece', 'emu_characters', 'Gece', 'Karanlıktan çıkıp ay ışığıyla vuran kedi.', 'Koyu mor tüylü, yıldızları seven bir gölge.', 'Büyücü', '{"power": 8, "speed": 9, "defense": 4}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.lokum', 'emu_characters', 'Lokum', 'Bakışıyla rakibine dövüşü unutturan tavşan.', 'Pembe, pudra şekeri kokan uzun kulaklı.', 'Destek', '{"power": 5, "speed": 7, "defense": 7}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.fistik', 'emu_characters', 'Fıstık', 'Yavaş ama yerinden kımıldamayan ayı.', 'Açık yeşil, tombul bir tatlıcı çırağı.', 'Dayanıklı', '{"power": 7, "speed": 3, "defense": 10}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.duman', 'emu_characters', 'Duman', 'Sis gibi gelip geçen, tutulması zor kedi.', 'Koyu gri, bacadan çıkmış gibi görünen kedi.', 'Hızlı', '{"power": 6, "speed": 10, "defense": 5}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.kiraz', 'emu_characters', 'Kiraz', 'Çekirdeklerini uzaktan fırlatan civciv.', 'Kıpkırmızı, dalından yeni kopmuş gibi.', 'Vurucu', '{"power": 7, "speed": 8, "defense": 5}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.bulut', 'emu_characters', 'Bulut', 'Üstüne yağmur yağdırıp hız kesen kurbağa.', 'Gökyüzü mavisi, pamuk gibi yumuşak.', 'Destek', '{"power": 5, "speed": 8, "defense": 8}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.piril', 'emu_characters', 'Pırıl', 'Işıltısıyla rakibin gözünü alan uzaylı.', 'Bembeyaz, durduğu yerde parlayan ziyaretçi.', 'Büyücü', '{"power": 7, "speed": 7, "defense": 5}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.mercan', 'emu_characters', 'Mercan', 'Taklayla dalıp rakibini deviren deniz kedisi.', 'Kırmızımsı turuncu, resiflerde yaşar.', 'Vurucu', '{"power": 7, "speed": 7, "defense": 7}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.dalga', 'emu_characters', 'Dalga', 'Suyu kabartıp rakipleri iten kurbağa.', 'Deniz mavisi, sörf yapmayı çok sever.', 'Büyücü', '{"power": 8, "speed": 7, "defense": 7}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.inci', 'emu_characters', 'İnci', 'Kabuğuna çekilip dayanan zarif tavşan.', 'İstiridyeden çıkmış gibi parlak beyaz.', 'Destek', '{"power": 4, "speed": 8, "defense": 8}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.yosun', 'emu_characters', 'Yosun', 'Deniz dibinden gelen ağır ve sarsılmaz ayı.', 'Koyu yeşil, kayalara yapışmış gibi duran dev.', 'Dayanıklı', '{"power": 8, "speed": 3, "defense": 10}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.lacivert', 'emu_characters', 'Lacivert', 'Derin sulara dayanan zırhlı robot.', 'Gece denizi renginde bir denizaltı dostu.', 'Dayanıklı', '{"power": 8, "speed": 5, "defense": 9}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.kopuk', 'emu_characters', 'Köpük', 'Rakibini köpüğe boğup yoran civciv.', 'Açık mavi, banyodan yeni çıkmış gibi.', 'Destek', '{"power": 4, "speed": 8, "defense": 6}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.kor', 'emu_characters', 'Kor', 'Alev alıp taklayla çarpan ateşli kedi.', 'Kızgın kömür gibi parlayan kırmızı tüyler.', 'Vurucu', '{"power": 10, "speed": 8, "defense": 5}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.buzul', 'emu_characters', 'Buzul', 'Nefesiyle yeri buza çeviren kutup ayısı.', 'Buz mavisi, karda gezen koca bir dost.', 'Dayanıklı', '{"power": 9, "speed": 4, "defense": 9}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.sakura', 'emu_characters', 'Sakura', 'Çiçek yapraklarıyla rakibini büyüleyen tavşan.', 'Baharda açan pembe ağaçların renginde.', 'Büyücü', '{"power": 6, "speed": 8, "defense": 6}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.neon', 'emu_characters', 'Neon', 'Karanlıkta parlayıp lazer yağdıran uzaylı.', 'Parlak yeşil, gece kulübü tabelası gibi.', 'Büyücü', '{"power": 8, "speed": 8, "defense": 5}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.altin_bip', 'emu_characters', 'Altın Bip', 'Som altın yumruğuyla yeri titreten robot.', 'Hazine sandığından çıkmış parlak makine.', 'Vurucu', '{"power": 8, "speed": 6, "defense": 8}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.zumrut', 'emu_characters', 'Zümrüt', 'Mücevher sertliğinde tepeden inen kurbağa.', 'Değerli bir yeşil taş gibi ışıldar.', 'Vurucu', '{"power": 8, "speed": 8, "defense": 6}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;
insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ('emu_characters.simsek', 'emu_characters', 'Şimşek', 'Çakıp geçen, göz yakalayamayan civciv.', 'Fırtınalı havada gökte parlayan sarı ışık gibi.', 'Hızlı', '{"power": 8, "speed": 10, "defense": 4}'::jsonb, null) on conflict (id) do update set name = excluded.name, description = excluded.description, hint = excluded.hint, role = excluded.role, scores = excluded.scores;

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


commit;

-- Kontrol: 6, 30, true, true gorunmeli.
select (select min_level from emu_aa.catalog_categories where id = 'emu_characters') as seviye,
       (select count(*) from emu_aa.catalog_items where category_id = 'emu_characters') as karakter,
       to_regprocedure('emu_aa.player_card(uuid)') is not null as oyuncu_karti,
       to_regprocedure('emu_aa.report_leave()') is not null as cikma_cezasi;
