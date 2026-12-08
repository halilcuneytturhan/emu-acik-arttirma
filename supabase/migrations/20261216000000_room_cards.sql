-- Eşleşme ekranında oyuncu kartı: odadaki oyuncuların rütbe seviyesi ve Pro'su.
-- Yalnızca aynı odadaki oyuncular görebilir.

create or replace function emu_aa.room_cards(p_room uuid)
returns jsonb language sql stable security definer set search_path = emu_aa, public as $$
  select case when not exists (
      select 1 from emu_aa.room_players me where me.room_id = p_room and me.user_id = auth.uid())
    then jsonb_build_object('cards', '[]'::jsonb)
    else jsonb_build_object('cards', coalesce((
      select jsonb_agg(jsonb_build_object(
        'user', rp.user_id, 'rank', coalesce(pc.rank, 0), 'pro', coalesce(pc.pro, false)))
      from emu_aa.room_players rp
      left join emu_aa.player_cosmetics pc on pc.user_id = rp.user_id
      where rp.room_id = p_room), '[]'::jsonb))
  end;
$$;

revoke all on function emu_aa.room_cards(uuid) from public, anon;
grant execute on function emu_aa.room_cards(uuid) to authenticated;
