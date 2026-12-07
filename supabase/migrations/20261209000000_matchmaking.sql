-- Hızlı eşleşme (tanımadığın oyuncularla), herkese açık odalar, boş
-- koltukları dolduran sunucu botları, hazır tepkiler ve maçtan kaçma cezası.
--
-- * quick_match: bekleyen herkese açık bir odaya koyar; yoksa rastgele
--   kategoride yeni bir eşleşme odası açar. Oda dolunca ya da bekleme süresi
--   bitince maç başlar; boş koltukları botlar doldurur.
-- * Botlar sunucuda oynar: sıra bota gelince ilk "tick" çağrısında
--   (kısa bir düşünme payından sonra) teklif verir ya da pas geçer.
-- * Serbest sohbet yoktur; yalnızca hazır tepkiler (emoji) gönderilir.
--
-- Uygulama: Supabase → SQL Editor → bu dosyanın tamamını çalıştır.

alter table emu_aa.rooms add column if not exists is_public boolean not null default false;
-- Eşleşme odası: bu andan sonra boş koltuklar botlarla doldurulup maç başlar.
alter table emu_aa.rooms add column if not exists fill_at timestamptz;
alter table emu_aa.matches add column if not exists reactions jsonb not null default '[]';

-- Maçtan sık kaçanlar için kısa bekleme cezası.
create table if not exists emu_aa.player_strikes (
  user_id uuid primary key,
  strikes int not null default 0,
  window_start timestamptz not null default now(),
  cooldown_until timestamptz
);
alter table emu_aa.player_strikes enable row level security;
revoke all on emu_aa.player_strikes from anon, authenticated;

create index if not exists rooms_public_lobby on emu_aa.rooms (mode, created_at)
  where is_public and status = 'lobby';

-- ---------------------------------------------------------------- görünümler
create or replace function emu_aa._room_json(p_room uuid) returns jsonb
language sql stable security definer set search_path = emu_aa, public as $$
  select jsonb_build_object(
    'id', r.id, 'code', r.code, 'host', r.host, 'categoryId', r.category_id,
    'mode', r.mode, 'status', r.status, 'matchId', r.match_id, 'maxPlayers', r.max_players,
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
    'id', m.id, 'roomId', m.room_id, 'categoryId', m.category_id, 'mode', m.mode,
    'status', m.status, 'players', m.players, 'totalLots', m.total_lots,
    'lotIndex', m.lot_index, 'opener', m.opener, 'price', m.price,
    'highBidder', m.high_bidder, 'passed', to_jsonb(m.passed), 'turn', m.turn,
    'version', m.version, 'lotId', m.lot_id, 'deadline', m.deadline,
    'serverNow', now(), 'currentItem', m.current_item, 'currentHint', m.current_hint,
    'sales', m.sales, 'turnSeconds', m.turn_seconds, 'unsold', to_jsonb(m.unsold),
    'reactions', m.reactions,
    'isPublic', (select r.is_public from emu_aa.rooms r where r.id = m.room_id),
    -- Botlar hiçbir zaman "ayrıldı" sayılmaz.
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

-- ---------------------------------------------------------------- maç kurulumu
-- Eşleşme odasının maçı: odadaki (hâlâ bağlı) oyuncular + boş koltuklara botlar.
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
  select array_agg(id) into v_lots from (
    select id from emu_aa.catalog_items where category_id = r.category_id
    order by random() limit total * 5) x;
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

-- ---------------------------------------------------------------- botlar
create or replace function emu_aa._is_bot(m emu_aa.matches, i int) returns boolean
language sql immutable as $$
  select coalesce((m.players -> i ->> 'bot')::boolean, false);
$$;

-- Bot kararı: kalan bütçeyi kalan yuvalara bölen "adil fiyat" etrafında
-- rastgele bir sınır; seçenek azaldıysa daha cesur.
create or replace function emu_aa._bot_move(m emu_aa.matches) returns emu_aa.matches
language plpgsql as $$
declare
  seat int := m.turn; pl jsonb := m.players -> m.turn;
  picks int; budget int; mx int; need int; lots_left int; target numeric; bid int;
begin
  picks := jsonb_array_length(pl -> 'picks');
  budget := (pl->>'budget')::int;
  mx := emu_aa._max_bid(budget, picks);
  need := 5 - picks;
  lots_left := m.total_lots - m.lot_index;
  target := budget::numeric / greatest(need, 1) * (0.65 + random() * 0.9);
  if m.mode = 'mystery' then target := target * 0.85; end if;
  if lots_left <= need + 1 then target := mx; end if;
  bid := m.price + case when random() < 0.15 then 2 else 1 end;
  if bid > mx then bid := m.price + 1; end if;
  if bid <= least(mx, greatest(1, floor(target)::int)) then
    m.price := bid;
    m.high_bidder := seat;
  else
    m.passed := array_append(m.passed, seat);
  end if;
  return emu_aa._advance(m, seat);
end $$;

-- Süre aşımı + bot hamleleri. Bot, sırası geldikten 1,2-2 sn sonra oynar.
create or replace function emu_aa.tick(p_match uuid)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare m emu_aa.matches; who int; guard int := 0; started timestamptz;
begin
  select * into m from emu_aa.matches where id = p_match for update;
  if not found then raise exception 'Maç bulunamadı'; end if;
  if not emu_aa.is_member(m.room_id) then raise exception 'Bu odanın üyesi değilsin'; end if;
  update emu_aa.room_players set last_seen = now() where room_id = m.room_id and user_id = auth.uid();
  if m.status = 'playing' and m.turn is not null and m.deadline is not null then
    if emu_aa._is_bot(m, m.turn) then
      started := m.deadline - make_interval(secs => m.turn_seconds);
      if now() > started + make_interval(secs => 1.2 + random() * 0.8) then
        m := emu_aa._bot_move(m);
        perform emu_aa._save(m);
      end if;
    elsif now() > m.deadline + interval '500 milliseconds' then
      who := m.turn;
      m.passed := array_append(m.passed, who);
      m := emu_aa._advance(m, who);
      perform emu_aa._save(m);
    end if;
  end if;
  return emu_aa._public(p_match);
end $$;

-- ---------------------------------------------------------------- eşleşme
create or replace function emu_aa._check_cooldown(uid uuid) returns void
language plpgsql security definer set search_path = emu_aa, public as $$
declare until timestamptz;
begin
  select cooldown_until into until from emu_aa.player_strikes where user_id = uid;
  if until is not null and until > now() then
    raise exception 'Sık sık maçtan ayrıldığın için % dakika sonra tekrar dene',
      ceil(extract(epoch from until - now()) / 60)::int;
  end if;
end $$;

create or replace function emu_aa.quick_match(p_nickname text, p_mode text)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid(); r emu_aa.rooms; n int; v_cat text; v jsonb; v_mode text := coalesce(p_mode, 'normal');
begin
  if uid is null then raise exception 'Oturum gerekli'; end if;
  if v_mode not in ('normal', 'mystery') then raise exception 'Geçersiz mod'; end if;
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
      and (select count(*) from emu_aa.room_players p where p.room_id = r2.id) < r2.max_players
      and not exists(select 1 from emu_aa.room_bans b where b.room_id = r2.id and b.user_id = uid)
    order by r2.created_at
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

  -- Yoksa yeni eşleşme odası: rastgele kategori, 4 kişilik, 25 sn bekleme.
  select c.id into v_cat from emu_aa.catalog_categories c
    where (select count(*) from emu_aa.catalog_items i where i.category_id = c.id) >= 20
    order by random() limit 1;
  if v_cat is null then raise exception 'Kategori bulunamadı'; end if;
  v := emu_aa.create_room(p_nickname, v_cat, v_mode, 4);
  update emu_aa.rooms set is_public = true, fill_at = now() + interval '25 seconds'
    where id = (v->>'id')::uuid;
  update emu_aa.room_players set ready = true where room_id = (v->>'id')::uuid;
  return emu_aa._room_json((v->>'id')::uuid);
end $$;

-- Bekleme ekranı birkaç saniyede bir çağırır: süre dolduysa botlarla başlatır.
create or replace function emu_aa.poll_quick(p_room uuid)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare r emu_aa.rooms;
begin
  if not emu_aa.is_member(p_room) then raise exception 'Bu odanın üyesi değilsin'; end if;
  update emu_aa.room_players set last_seen = now() where room_id = p_room and user_id = auth.uid();
  select * into r from emu_aa.rooms where id = p_room;
  if r.status = 'lobby' and r.fill_at is not null and now() >= r.fill_at then
    perform emu_aa._begin_quick(p_room);
  end if;
  return emu_aa._room_json(p_room);
end $$;

-- Oda sahibi kendi odasını herkese açık yapabilir: hızlı eşleşme arayanlar
-- da katılır (başlatma yine oda sahibindedir).
create or replace function emu_aa.set_room_public(p_room uuid, p_public boolean)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare r emu_aa.rooms;
begin
  select * into r from emu_aa.rooms where id = p_room for update;
  if not found then raise exception 'Oda bulunamadı'; end if;
  if r.host is distinct from auth.uid() then raise exception 'Yalnızca oda sahibi değiştirebilir'; end if;
  if r.status <> 'lobby' then raise exception 'Maç başlamış'; end if;
  update emu_aa.rooms set is_public = coalesce(p_public, false), updated_at = now() where id = p_room;
  return emu_aa._room_json(p_room);
end $$;

-- ---------------------------------------------------------------- tepkiler
-- Serbest sohbet yok: yalnızca bu listedeki tepkiler. Oyuncu başına 1,5 sn'de bir.
create or replace function emu_aa.react(p_match uuid, p_emoji text)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare m emu_aa.matches; seat int; last timestamptz; nextid int;
begin
  if p_emoji not in ('👏', '😂', '😱', '🔥', '😎', '🙈') then raise exception 'Geçersiz tepki'; end if;
  select * into m from emu_aa.matches where id = p_match for update;
  if not found then raise exception 'Maç bulunamadı'; end if;
  seat := emu_aa._seat_of(m, auth.uid());
  if seat is null then raise exception 'Bu maçın oyuncusu değilsin'; end if;
  select max((e->>'at')::timestamptz) into last from jsonb_array_elements(m.reactions) e
    where (e->>'seat')::int = seat;
  if last is not null and now() - last < interval '1.5 seconds' then return emu_aa._public(p_match); end if;
  select coalesce(max((e->>'id')::int), 0) + 1 into nextid from jsonb_array_elements(m.reactions) e;
  -- Son 8 tepki tutulur; sürüm (version) değişmez, teklifleri etkilemez.
  update emu_aa.matches set
    reactions = (
      select coalesce(jsonb_agg(x order by (x->>'id')::int), '[]'::jsonb) from (
        select x from jsonb_array_elements(m.reactions || jsonb_build_array(jsonb_build_object(
          'id', nextid, 'seat', seat, 'emoji', p_emoji, 'at', now()))) x
        order by (x->>'id')::int desc limit 8) y),
    updated_at = now()
  where id = p_match;
  return emu_aa._public(p_match);
end $$;

-- ---------------------------------------------------------------- kaçma cezası
-- Herkese açık maçtan maç sürerken çıkmak bir "kaçış" sayılır; 24 saatte
-- 3 kaçış 5 dakikalık eşleşme yasağı getirir.
create or replace function emu_aa.leave_match(p_room uuid)
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare uid uuid := auth.uid(); r emu_aa.rooms; s emu_aa.player_strikes;
begin
  update emu_aa.room_players set left_match = true, rematch_vote = false
    where room_id = p_room and user_id = uid;
  select * into r from emu_aa.rooms where id = p_room;
  if not found or not r.is_public or r.status <> 'playing' or uid is null then return; end if;
  insert into emu_aa.player_strikes(user_id) values (uid) on conflict (user_id) do nothing;
  select * into s from emu_aa.player_strikes where user_id = uid for update;
  if s.window_start < now() - interval '24 hours' then
    s.strikes := 0; s.window_start := now();
  end if;
  s.strikes := s.strikes + 1;
  if s.strikes >= 3 then
    s.cooldown_until := now() + interval '5 minutes';
    s.strikes := 0; s.window_start := now();
  end if;
  update emu_aa.player_strikes
    set strikes = s.strikes, window_start = s.window_start, cooldown_until = s.cooldown_until
    where user_id = uid;
end $$;

-- ---------------------------------------------------------------- yetkiler
revoke all on function emu_aa._begin_quick(uuid) from public, anon, authenticated;
revoke all on function emu_aa._bot_move(emu_aa.matches) from public, anon, authenticated;
revoke all on function emu_aa._check_cooldown(uuid) from public, anon, authenticated;
revoke all on function emu_aa.quick_match(text, text) from public, anon;
revoke all on function emu_aa.poll_quick(uuid) from public, anon;
revoke all on function emu_aa.set_room_public(uuid, boolean) from public, anon;
revoke all on function emu_aa.react(uuid, text) from public, anon;
grant execute on function emu_aa.quick_match(text, text) to authenticated;
grant execute on function emu_aa.poll_quick(uuid) to authenticated;
grant execute on function emu_aa.set_room_public(uuid, boolean) to authenticated;
grant execute on function emu_aa.react(uuid, text) to authenticated;
grant execute on function emu_aa._is_bot(emu_aa.matches, int) to authenticated;
