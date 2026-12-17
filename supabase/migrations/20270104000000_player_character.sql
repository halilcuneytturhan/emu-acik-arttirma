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
