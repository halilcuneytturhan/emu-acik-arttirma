-- Dokunarak teklif kuralları (istemci motoru lib/game/engine.dart ile aynı):
--  * Açılışta otomatik 1 paralık teklif YOK; açan oyuncu 1 ile açar ya da pas geçer.
--  * İlk açılış rastgele, sonra sırayla döner.
--  * Kimse teklif vermezse seçenek satılmadan geçilir; aynı seçenek kuyruğun
--    sonuna yalnızca bir kez geri konur.
--  * Yalnızca kazanan öder (değişmedi).

alter table emu_aa.matches add column if not exists unsold int[] not null default '{}';
-- 12, 2/3/4'e tam bölünür: % player_count dağılımı eşit kalır.
alter table emu_aa.matches alter column next_opener set default floor(random() * 12)::int;
alter table emu_aa.match_secrets add column if not exists requeued text[] not null default '{}';

create or replace function emu_aa._all_full(m emu_aa.matches) returns boolean
language sql immutable as $$
  select not exists(select 1 from jsonb_array_elements(m.players) e
                    where jsonb_array_length(e -> 'picks') < 5);
$$;

create or replace function emu_aa._open_lot(m emu_aa.matches) returns emu_aa.matches
language plpgsql as $$
declare
  o int; k int;
  v_item text; v_hint text;
  lots text[];
begin
  if m.lot_index >= m.total_lots or emu_aa._all_full(m) then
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
  m.price := 0;
  m.high_bidder := -1;
  m.lot_id := gen_random_uuid();
  select s.lots into lots from emu_aa.match_secrets s where s.match_id = m.id;
  v_item := lots[m.lot_index + 1];
  select hint into v_hint from emu_aa.catalog_items where id = v_item;
  if m.mode = 'mystery' then
    m.current_item := null;
    m.current_hint := v_hint;
  else
    m.current_item := v_item;
    m.current_hint := null;
  end if;
  m.turn := case when emu_aa._eligible(m, o) then o else emu_aa._next_turn(m, o) end;
  m.deadline := case when m.turn is null then null
                     else now() + make_interval(secs => m.turn_seconds) end;
  return m;
end $$;

create or replace function emu_aa._advance(m emu_aa.matches, p_from int) returns emu_aa.matches
language plpgsql as $$
declare
  w int; item text; v_lots text[]; v_rq text[]; pl jsonb;
begin
  m.turn := emu_aa._next_turn(m, p_from);
  if m.turn is not null then
    m.deadline := now() + make_interval(secs => m.turn_seconds);
    return m;
  end if;
  while m.status = 'playing' and m.turn is null and m.lot_index < m.total_lots loop
    select s.lots, s.requeued into v_lots, v_rq from emu_aa.match_secrets s where s.match_id = m.id;
    item := v_lots[m.lot_index + 1];
    if m.high_bidder < 0 then
      -- Satılmadı: bir kez kuyruğun sonuna.
      m.unsold := array_append(m.unsold, m.lot_index);
      if not (item = any(v_rq)) then
        update emu_aa.match_secrets s2
           set lots = array_append(s2.lots, item), requeued = array_append(s2.requeued, item)
         where s2.match_id = m.id;
        m.total_lots := m.total_lots + 1;
      end if;
    else
      w := m.high_bidder;
      pl := m.players -> w;
      pl := jsonb_set(pl, '{budget}', to_jsonb((pl->>'budget')::int - m.price));
      pl := jsonb_set(pl, '{picks}', (pl -> 'picks') || to_jsonb(item));
      pl := jsonb_set(pl, '{prices}', (pl -> 'prices') || to_jsonb(m.price));
      m.players := jsonb_set(m.players, array[w::text], pl);
      m.sales := m.sales || jsonb_build_object('lot', m.lot_index, 'item', item,
                                               'winner', w, 'price', m.price);
    end if;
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
    unsold = m.unsold, total_lots = m.total_lots,
    updated_at = now()
  where id = m.id;
  if m.status = 'finished' then
    update emu_aa.rooms set status = 'finished', updated_at = now() where id = m.room_id;
  end if;
end $$;

create or replace function emu_aa._public(p_match uuid) returns jsonb
language sql stable security definer set search_path = emu_aa, public as $$
  select jsonb_build_object(
    'id', m.id, 'roomId', m.room_id, 'categoryId', m.category_id, 'mode', m.mode,
    'status', m.status, 'players', m.players, 'totalLots', m.total_lots,
    'lotIndex', m.lot_index, 'opener', m.opener, 'price', m.price,
    'highBidder', m.high_bidder, 'passed', to_jsonb(m.passed), 'turn', m.turn,
    'version', m.version, 'lotId', m.lot_id, 'deadline', m.deadline,
    'serverNow', now(), 'currentItem', m.current_item, 'currentHint', m.current_hint,
    'sales', m.sales, 'turnSeconds', m.turn_seconds, 'unsold', to_jsonb(m.unsold))
  from emu_aa.matches m where m.id = p_match;
$$;
