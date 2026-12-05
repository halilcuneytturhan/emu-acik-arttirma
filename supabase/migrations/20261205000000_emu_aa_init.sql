-- EMU Açık Artırma: online oyun şeması.
--
-- Tüm tablolar ayrı `emu_aa` şemasındadır; başka uygulamaların tablolarına
-- dokunulmaz. Tercihen bu oyuna ait AYRI bir Supabase projesine uygulayın.
--
-- Güvenlik modeli:
--  * Tek yetkili oyun durumu sunucudadır. İstemci yalnızca SECURITY DEFINER
--    işlevlerini çağırabilir; tablolara doğrudan yazma izni yoktur.
--  * Gizli satış sırası (`match_secrets`) ve katalog tabloları için hiçbir
--    SELECT politikası yoktur: normal istemci sorgularıyla okunamaz.
--  * Gizemli modda, satılmamış seçeneğin kimliği herkese açık satıra yazılmaz;
--    yalnızca ipucu yazılır. Kimlik satış kesinleşince `sales` içinde açılır.
--  * Her işlem: üyelik, maç durumu, açık artırma kimliği, durum sürümü, sıra,
--    süre, fiyat, bütçe rezervi, beş seçim sınırı ve pas durumu doğrulanır.
--  * `action_id` ile idempotent: aynı istek iki kez uygulanmaz.
--  * Realtime yalnızca bildirim içindir; kesin işlemler bu işlevlerde yapılır.

create schema if not exists emu_aa;
grant usage on schema emu_aa to authenticated, service_role;

-- ---------------------------------------------------------------- katalog
create table if not exists emu_aa.catalog_categories (
  id text primary key,
  rule_version int not null,
  data_version text not null,
  primary_criterion text not null,
  criteria jsonb not null,
  meta jsonb not null default '{}'
);

create table if not exists emu_aa.catalog_items (
  id text primary key,
  category_id text not null references emu_aa.catalog_categories(id) on delete cascade,
  name text not null,
  description text not null,
  hint text not null,
  role text,
  scores jsonb not null
);
create index if not exists catalog_items_category on emu_aa.catalog_items(category_id);

-- ---------------------------------------------------------------- odalar
create table if not exists emu_aa.rooms (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  host uuid not null,
  category_id text not null references emu_aa.catalog_categories(id),
  mode text not null default 'normal' check (mode in ('normal', 'mystery')),
  status text not null default 'lobby' check (status in ('lobby', 'playing', 'finished')),
  match_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists emu_aa.room_players (
  room_id uuid not null references emu_aa.rooms(id) on delete cascade,
  user_id uuid not null,
  nickname text not null check (char_length(nickname) between 1 and 24),
  joined_at timestamptz not null default now(),
  ready boolean not null default false,
  last_seen timestamptz not null default now(),
  primary key (room_id, user_id)
);

-- ---------------------------------------------------------------- maçlar
create table if not exists emu_aa.matches (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references emu_aa.rooms(id) on delete cascade,
  category_id text not null,
  mode text not null,
  player_count int not null check (player_count between 2 and 4),
  status text not null default 'playing' check (status in ('playing', 'finished')),
  -- players: [{seat, user, nickname, budget, picks:[itemId], prices:[int]}]
  players jsonb not null,
  total_lots int not null,
  lot_index int not null default 0,
  next_opener int not null default 0,
  opener int not null default 0,
  price int not null default 0,
  high_bidder int not null default -1,
  passed int[] not null default '{}',
  turn int,
  version int not null default 0,
  lot_id uuid,
  deadline timestamptz,
  -- Herkese açık seçenek bilgisi: normal modda kimlik, gizemli modda null.
  current_item text,
  current_hint text,
  -- sales: [{lot, item, winner, price}] (satış sonrası herkese açık)
  sales jsonb not null default '[]',
  turn_seconds int not null default 20,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Gizli satış sırası: istemciler okuyamaz.
create table if not exists emu_aa.match_secrets (
  match_id uuid primary key references emu_aa.matches(id) on delete cascade,
  lots text[] not null
);

create table if not exists emu_aa.match_actions (
  action_id uuid primary key,
  match_id uuid not null references emu_aa.matches(id) on delete cascade,
  user_id uuid not null,
  kind text not null,
  amount int,
  applied_version int,
  created_at timestamptz not null default now()
);

create table if not exists emu_aa.match_results (
  match_id uuid primary key references emu_aa.matches(id) on delete cascade,
  verdict jsonb not null,
  created_at timestamptz not null default now()
);

create table if not exists emu_aa.judge_cache (
  key text primary key,
  verdict jsonb not null,
  model text not null,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------- RLS
alter table emu_aa.catalog_categories enable row level security;
alter table emu_aa.catalog_items enable row level security;
alter table emu_aa.rooms enable row level security;
alter table emu_aa.room_players enable row level security;
alter table emu_aa.matches enable row level security;
alter table emu_aa.match_secrets enable row level security;
alter table emu_aa.match_actions enable row level security;
alter table emu_aa.match_results enable row level security;
alter table emu_aa.judge_cache enable row level security;

create or replace function emu_aa.is_member(p_room uuid) returns boolean
language sql stable security definer set search_path = emu_aa, public as $$
  select exists(select 1 from emu_aa.room_players where room_id = p_room and user_id = auth.uid());
$$;

drop policy if exists rooms_read on emu_aa.rooms;
create policy rooms_read on emu_aa.rooms for select to authenticated
  using (emu_aa.is_member(id));
drop policy if exists room_players_read on emu_aa.room_players;
create policy room_players_read on emu_aa.room_players for select to authenticated
  using (emu_aa.is_member(room_id));
drop policy if exists matches_read on emu_aa.matches;
create policy matches_read on emu_aa.matches for select to authenticated
  using (emu_aa.is_member(room_id));
drop policy if exists results_read on emu_aa.match_results;
create policy results_read on emu_aa.match_results for select to authenticated
  using (exists(select 1 from emu_aa.matches m where m.id = match_id and emu_aa.is_member(m.room_id)));
-- catalog_*, match_secrets, match_actions, judge_cache: politika YOK (istemci okuyamaz).

grant select on emu_aa.rooms, emu_aa.room_players, emu_aa.matches, emu_aa.match_results to authenticated;
revoke insert, update, delete on all tables in schema emu_aa from authenticated, anon;
grant all on all tables in schema emu_aa to service_role;

-- ---------------------------------------------------------------- yardımcılar
create or replace function emu_aa._max_bid(p_budget int, p_picks int) returns int
language sql immutable as $$
  select case when 5 - p_picks <= 0 then 0 else p_budget - (5 - p_picks - 1) end;
$$;

create or replace function emu_aa._seat_of(p_match emu_aa.matches, p_user uuid) returns int
language sql immutable as $$
  select (e->>'seat')::int from jsonb_array_elements(p_match.players) e
  where (e->>'user')::uuid = p_user limit 1;
$$;

create or replace function emu_aa._eligible(m emu_aa.matches, i int) returns boolean
language plpgsql immutable as $$
declare
  p jsonb := m.players -> i;
  picks int := jsonb_array_length(p -> 'picks');
begin
  return picks < 5
     and i <> m.high_bidder
     and not (i = any(m.passed))
     and emu_aa._max_bid((p->>'budget')::int, picks) > m.price;
end $$;

create or replace function emu_aa._next_turn(m emu_aa.matches, p_from int) returns int
language plpgsql immutable as $$
declare k int; i int;
begin
  for k in 1..m.player_count loop
    i := (p_from + k) % m.player_count;
    if emu_aa._eligible(m, i) then return i; end if;
  end loop;
  return null;
end $$;

-- Yeni açık artırmayı açar: dönüşümlü açılış, dolan oyuncu atlanır,
-- açan oyuncu adına otomatik 1 paralık teklif.
create or replace function emu_aa._open_lot(m emu_aa.matches) returns emu_aa.matches
language plpgsql as $$
declare
  o int; k int;
  v_item text; v_hint text;
  lots text[];
begin
  if m.lot_index >= m.total_lots then
    m.status := 'finished'; m.turn := null; m.deadline := null;
    m.current_item := null; m.current_hint := null; m.lot_id := null;
    return m;
  end if;
  o := m.next_opener % m.player_count;
  for k in 1..m.player_count loop
    exit when jsonb_array_length(m.players -> o -> 'picks') < 5;
    o := (o + 1) % m.player_count;
  end loop;
  m.opener := o;
  m.next_opener := (o + 1) % m.player_count;
  m.passed := '{}';
  m.price := 1;
  m.high_bidder := o;
  m.lot_id := gen_random_uuid();
  select s.lots into lots from emu_aa.match_secrets s where s.match_id = m.id;
  v_item := lots[m.lot_index + 1];
  select hint into v_hint from emu_aa.catalog_items where id = v_item;
  if m.mode = 'mystery' then
    m.current_item := null;      -- kimlik gizli kalır
    m.current_hint := v_hint;
  else
    m.current_item := v_item;
    m.current_hint := null;
  end if;
  m.turn := emu_aa._next_turn(m, o);
  m.deadline := case when m.turn is null then null
                     else now() + make_interval(secs => m.turn_seconds) end;
  return m;
end $$;

-- Sıra ilerletir; kimse kalmadıysa satışı TEK SEFER kesinleştirir.
create or replace function emu_aa._advance(m emu_aa.matches, p_from int) returns emu_aa.matches
language plpgsql as $$
declare
  w int; item text; lots text[]; pl jsonb;
begin
  m.turn := emu_aa._next_turn(m, p_from);
  if m.turn is not null then
    m.deadline := now() + make_interval(secs => m.turn_seconds);
    return m;
  end if;
  select s.lots into lots from emu_aa.match_secrets s where s.match_id = m.id;
  while m.status = 'playing' and m.turn is null and m.lot_index < m.total_lots loop
    w := m.high_bidder;
    item := lots[m.lot_index + 1];
    pl := m.players -> w;
    pl := jsonb_set(pl, '{budget}', to_jsonb((pl->>'budget')::int - m.price));
    pl := jsonb_set(pl, '{picks}', (pl -> 'picks') || to_jsonb(item));
    pl := jsonb_set(pl, '{prices}', (pl -> 'prices') || to_jsonb(m.price));
    m.players := jsonb_set(m.players, array[w::text], pl);
    m.sales := m.sales || jsonb_build_object('lot', m.lot_index, 'item', item,
                                             'winner', w, 'price', m.price);
    m.lot_index := m.lot_index + 1;
    m := emu_aa._open_lot(m);
  end loop;
  return m;
end $$;

create or replace function emu_aa._save(m emu_aa.matches) returns void
language plpgsql as $$
begin
  update emu_aa.matches set
    players = m.players, lot_index = m.lot_index, next_opener = m.next_opener,
    opener = m.opener, price = m.price, high_bidder = m.high_bidder,
    passed = m.passed, turn = m.turn, version = m.version + 1, lot_id = m.lot_id,
    deadline = m.deadline, current_item = m.current_item,
    current_hint = m.current_hint, sales = m.sales, status = m.status,
    updated_at = now()
  where id = m.id;
  if m.status = 'finished' then
    update emu_aa.rooms set status = 'finished', updated_at = now() where id = m.room_id;
  end if;
end $$;

-- Herkese açık maç görünümü (gizli sıra içermez).
create or replace function emu_aa._public(p_match uuid) returns jsonb
language sql stable security definer set search_path = emu_aa, public as $$
  select jsonb_build_object(
    'id', m.id, 'roomId', m.room_id, 'categoryId', m.category_id, 'mode', m.mode,
    'status', m.status, 'players', m.players, 'totalLots', m.total_lots,
    'lotIndex', m.lot_index, 'opener', m.opener, 'price', m.price,
    'highBidder', m.high_bidder, 'passed', to_jsonb(m.passed), 'turn', m.turn,
    'version', m.version, 'lotId', m.lot_id, 'deadline', m.deadline,
    'serverNow', now(), 'currentItem', m.current_item, 'currentHint', m.current_hint,
    'sales', m.sales, 'turnSeconds', m.turn_seconds)
  from emu_aa.matches m where m.id = p_match;
$$;

create or replace function emu_aa._room_json(p_room uuid) returns jsonb
language sql stable security definer set search_path = emu_aa, public as $$
  select jsonb_build_object(
    'id', r.id, 'code', r.code, 'host', r.host, 'categoryId', r.category_id,
    'mode', r.mode, 'status', r.status, 'matchId', r.match_id,
    'players', coalesce((select jsonb_agg(jsonb_build_object(
        'user', p.user_id, 'nickname', p.nickname, 'ready', p.ready,
        'lastSeen', p.last_seen) order by p.joined_at)
      from emu_aa.room_players p where p.room_id = r.id), '[]'))
  from emu_aa.rooms r where r.id = p_room;
$$;

-- ---------------------------------------------------------------- oda işlevleri
create or replace function emu_aa.create_room(p_nickname text, p_category text, p_mode text)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  v_code text; v_room uuid; uid uuid := auth.uid();
  alphabet text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  i int;
begin
  if uid is null then raise exception 'Oturum gerekli'; end if;
  if not exists(select 1 from emu_aa.catalog_categories where id = p_category) then
    raise exception 'Kategori bulunamadı';
  end if;
  loop
    v_code := '';
    for i in 1..5 loop
      v_code := v_code || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
    end loop;
    exit when not exists(select 1 from emu_aa.rooms where code = v_code);
  end loop;
  insert into emu_aa.rooms(code, host, category_id, mode)
    values (v_code, uid, p_category, coalesce(p_mode, 'normal')) returning id into v_room;
  insert into emu_aa.room_players(room_id, user_id, nickname)
    values (v_room, uid, left(trim(p_nickname), 24));
  return emu_aa._room_json(v_room);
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
  if n >= 4 then raise exception 'Oda dolu'; end if;
  insert into emu_aa.room_players(room_id, user_id, nickname)
    values (r.id, uid, left(trim(p_nickname), 24));
  update emu_aa.rooms set updated_at = now() where id = r.id;
  return emu_aa._room_json(r.id);
end $$;

create or replace function emu_aa.set_ready(p_room uuid, p_ready boolean)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
begin
  update emu_aa.room_players set ready = p_ready, last_seen = now()
    where room_id = p_room and user_id = auth.uid();
  if not found then raise exception 'Bu odanın üyesi değilsin'; end if;
  update emu_aa.rooms set updated_at = now() where id = p_room;
  return emu_aa._room_json(p_room);
end $$;

create or replace function emu_aa.update_room(p_room uuid, p_category text, p_mode text)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare r emu_aa.rooms;
begin
  select * into r from emu_aa.rooms where id = p_room for update;
  if not found then raise exception 'Oda bulunamadı'; end if;
  if r.host is distinct from auth.uid() then raise exception 'Yalnızca oda sahibi değiştirebilir'; end if;
  if r.status <> 'lobby' then raise exception 'Maç başlamış'; end if;
  if p_mode not in ('normal', 'mystery') then raise exception 'Geçersiz mod'; end if;
  if not exists(select 1 from emu_aa.catalog_categories where id = p_category) then
    raise exception 'Kategori bulunamadı';
  end if;
  update emu_aa.rooms set category_id = p_category, mode = p_mode, updated_at = now() where id = p_room;
  -- Ayarlar değişince hazır durumları sıfırlanır.
  update emu_aa.room_players set ready = false where room_id = p_room and user_id <> r.host;
  return emu_aa._room_json(p_room);
end $$;

-- Lobiden ayrılma; oda sahibi ayrılırsa yönetim sıradaki oyuncuya geçer.
create or replace function emu_aa.leave_room(p_room uuid)
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare r emu_aa.rooms; nxt uuid;
begin
  select * into r from emu_aa.rooms where id = p_room for update;
  if not found then return; end if;
  if r.status <> 'lobby' then return; end if;   -- maç sırasında koltuk korunur
  delete from emu_aa.room_players where room_id = p_room and user_id = auth.uid();
  if r.host = auth.uid() then
    select user_id into nxt from emu_aa.room_players where room_id = p_room order by joined_at limit 1;
    if nxt is null then delete from emu_aa.rooms where id = p_room;
    else update emu_aa.rooms set host = nxt, updated_at = now() where id = p_room; end if;
  end if;
end $$;

create or replace function emu_aa.heartbeat(p_room uuid)
returns void language sql security definer set search_path = emu_aa, public as $$
  update emu_aa.room_players set last_seen = now() where room_id = p_room and user_id = auth.uid();
$$;

create or replace function emu_aa.start_match(p_room uuid)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  r emu_aa.rooms; n int; m emu_aa.matches; v_lots text[]; v_players jsonb;
begin
  select * into r from emu_aa.rooms where id = p_room for update;
  if not found then raise exception 'Oda bulunamadı'; end if;
  if r.host is distinct from auth.uid() then raise exception 'Yalnızca oda sahibi başlatabilir'; end if;
  if r.status <> 'lobby' then raise exception 'Maç zaten başladı'; end if;
  select count(*) into n from emu_aa.room_players where room_id = p_room;
  if n < 2 then raise exception 'En az 2 oyuncu gerekli'; end if;
  if exists(select 1 from emu_aa.room_players where room_id = p_room and not ready and user_id <> r.host) then
    raise exception 'Herkes hazır değil';
  end if;
  -- Kategori havuzundan tekrarsız n*5 seçenek, sunucuda rastgele.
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
  m.version := -1;   -- _save sürümü 0'a çeker
  perform emu_aa._save(m);
  update emu_aa.rooms set status = 'playing', match_id = m.id, updated_at = now() where id = p_room;
  return emu_aa._public(m.id);
end $$;

-- ---------------------------------------------------------------- maç işlevleri
create or replace function emu_aa._apply(p_match uuid, p_action uuid, p_lot uuid,
                                         p_version int, p_kind text, p_amount int)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  m emu_aa.matches; seat int; pl jsonb; mx int; inserted int;
begin
  if auth.uid() is null then raise exception 'Oturum gerekli'; end if;
  select * into m from emu_aa.matches where id = p_match for update;
  if not found then raise exception 'Maç bulunamadı'; end if;
  if not emu_aa.is_member(m.room_id) then raise exception 'Bu odanın üyesi değilsin'; end if;
  -- İdempotentlik: aynı işlem kimliği ikinci kez uygulanmaz.
  insert into emu_aa.match_actions(action_id, match_id, user_id, kind, amount)
    values (p_action, p_match, auth.uid(), p_kind, p_amount)
    on conflict (action_id) do nothing;
  get diagnostics inserted = row_count;
  if inserted = 0 then return emu_aa._public(p_match); end if;

  if m.status <> 'playing' then raise exception 'Maç bitti'; end if;
  if p_lot is distinct from m.lot_id then raise exception 'Bu açık artırma kapandı'; end if;
  if p_version <> m.version then raise exception 'Durum güncel değil'; end if;
  seat := emu_aa._seat_of(m, auth.uid());
  if m.turn is distinct from seat then raise exception 'Sıra sende değil'; end if;
  if m.deadline is not null and now() > m.deadline then raise exception 'Süre doldu'; end if;
  pl := m.players -> seat;
  if jsonb_array_length(pl -> 'picks') >= 5 then raise exception 'Beş seçimin tamam'; end if;
  if seat = any(m.passed) then raise exception 'Bu açık artırmada pas geçtin'; end if;

  if p_kind = 'bid' then
    mx := emu_aa._max_bid((pl->>'budget')::int, jsonb_array_length(pl -> 'picks'));
    if p_amount is null or p_amount <= m.price then raise exception 'Teklif mevcut fiyattan yüksek olmalı'; end if;
    if p_amount > mx then raise exception 'Bu tur en fazla % verebilirsin', mx; end if;
    m.price := p_amount;
    m.high_bidder := seat;
  elsif p_kind = 'pass' then
    m.passed := array_append(m.passed, seat);
  else
    raise exception 'Geçersiz işlem';
  end if;
  m := emu_aa._advance(m, seat);
  perform emu_aa._save(m);
  update emu_aa.match_actions set applied_version = m.version + 1 where action_id = p_action;
  return emu_aa._public(p_match);
end $$;

create or replace function emu_aa.place_bid(p_match uuid, p_action uuid, p_lot uuid, p_version int, p_amount int)
returns jsonb language sql security definer set search_path = emu_aa, public as $$
  select emu_aa._apply(p_match, p_action, p_lot, p_version, 'bid', p_amount);
$$;

create or replace function emu_aa.pass_bid(p_match uuid, p_action uuid, p_lot uuid, p_version int)
returns jsonb language sql security definer set search_path = emu_aa, public as $$
  select emu_aa._apply(p_match, p_action, p_lot, p_version, 'pass', null);
$$;

-- Süre dolduysa sıradaki oyuncu pas geçmiş sayılır. Herhangi bir üye
-- çağırabilir; kararı sunucu saati verir (istemci saati değil).
create or replace function emu_aa.tick(p_match uuid)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare m emu_aa.matches; who int;
begin
  select * into m from emu_aa.matches where id = p_match for update;
  if not found then raise exception 'Maç bulunamadı'; end if;
  if not emu_aa.is_member(m.room_id) then raise exception 'Bu odanın üyesi değilsin'; end if;
  update emu_aa.room_players set last_seen = now() where room_id = m.room_id and user_id = auth.uid();
  if m.status = 'playing' and m.turn is not null and m.deadline is not null
     and now() > m.deadline + interval '500 milliseconds' then
    who := m.turn;
    m.passed := array_append(m.passed, who);
    m := emu_aa._advance(m, who);
    perform emu_aa._save(m);
  end if;
  return emu_aa._public(p_match);
end $$;

-- Yeniden bağlanma: önce güncel snapshot (gerekirse süre aşımını işler).
create or replace function emu_aa.get_match(p_match uuid)
returns jsonb language sql security definer set search_path = emu_aa, public as $$
  select emu_aa.tick(p_match);
$$;

create or replace function emu_aa.get_room(p_room uuid)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
begin
  if not emu_aa.is_member(p_room) then raise exception 'Bu odanın üyesi değilsin'; end if;
  return emu_aa._room_json(p_room);
end $$;

revoke all on all functions in schema emu_aa from public, anon;
grant execute on function
  emu_aa.create_room(text, text, text), emu_aa.join_room(text, text),
  emu_aa.set_ready(uuid, boolean), emu_aa.update_room(uuid, text, text),
  emu_aa.leave_room(uuid), emu_aa.heartbeat(uuid), emu_aa.start_match(uuid),
  emu_aa.place_bid(uuid, uuid, uuid, int, int), emu_aa.pass_bid(uuid, uuid, uuid, int),
  emu_aa.tick(uuid), emu_aa.get_match(uuid), emu_aa.get_room(uuid),
  emu_aa.is_member(uuid)
to authenticated;
grant execute on all functions in schema emu_aa to service_role;

-- Realtime bildirimleri (yetki yine RLS ile sınırlıdır).
do $$ begin
  begin alter publication supabase_realtime add table emu_aa.matches; exception when others then null; end;
  begin alter publication supabase_realtime add table emu_aa.rooms; exception when others then null; end;
  begin alter publication supabase_realtime add table emu_aa.room_players; exception when others then null; end;
  begin alter publication supabase_realtime add table emu_aa.match_results; exception when others then null; end;
end $$;
