-- Arkadaş odasında maç bitince odadan çıkmadan kategori değiştirme.
-- Oda sahibi sonuç ekranında yeni kategori/mod seçer; "Tekrar oyna" oyları
-- sıfırlanır, herkes yeniden onaylayınca yeni maç yeni kategoriyle açılır.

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

-- Maç görünümüne odanın sahibi ve sıradaki maçın kategorisi/modu eklenir.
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
    'roomHost', (select r.host from emu_aa.rooms r where r.id = m.room_id),
    'roomCategory', (select r.category_id from emu_aa.rooms r where r.id = m.room_id),
    'roomMode', (select r.mode from emu_aa.rooms r where r.id = m.room_id),
    'cosmetics', coalesce((
      select jsonb_agg(jsonb_build_object(
        'seat', (pl->>'seat')::int, 'currency', pc.currency, 'rank', pc.rank, 'pro', pc.pro))
      from jsonb_array_elements(m.players) pl
      join emu_aa.player_cosmetics pc on pc.user_id = (pl->>'user')::uuid
      where coalesce((pl->>'bot')::boolean, false) = false), '[]'::jsonb),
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
