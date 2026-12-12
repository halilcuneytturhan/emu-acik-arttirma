-- Açan oyuncu pas geçemez: seçeneği ilk açan, kimse teklif vermemişken en az
-- 1 vermek zorundadır (kötü bir seçenek gelse bile). Pas, süre aşımı ve bot
-- pası tek noktadan, _advance içinde 1 paralık açılışa çevrilir.

create or replace function emu_aa._advance(m emu_aa.matches, p_from int) returns emu_aa.matches
language plpgsql as $$
declare
  w int; item text; v_lots text[]; v_rq text[]; pl jsonb;
begin
  -- Açan oyuncu pas geçemez: henüz teklif yokken pas (ya da süre aşımı,
  -- bot pası) 1 ile açmak sayılır. İstemci motoru lib/game/engine.dart ile aynı.
  if m.high_bidder < 0 and p_from = any(m.passed) then
    pl := m.players -> p_from;
    if emu_aa._max_bid((pl->>'budget')::int, jsonb_array_length(pl -> 'picks')) >= 1 then
      m.passed := array_remove(m.passed, p_from);
      m.price := 1;
      m.high_bidder := p_from;
    end if;
  end if;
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
