-- Rövanş: maç bitince aynı oda lobiye döner; oyuncular aynı kalır, herkes
-- yeniden "Hazırım" der ve oda sahibi yeni maçı başlatır.
--
-- Uygulama: Supabase → SQL Editor → bu dosyanın tamamını çalıştır.

create or replace function emu_aa.rematch(p_room uuid)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare r emu_aa.rooms;
begin
  select * into r from emu_aa.rooms where id = p_room for update;
  if not found then raise exception 'Oda bulunamadı'; end if;
  if not exists(select 1 from emu_aa.room_players where room_id = p_room and user_id = auth.uid()) then
    raise exception 'Bu odanın üyesi değilsin';
  end if;
  if r.status = 'playing' then raise exception 'Maç henüz bitmedi'; end if;
  if r.status = 'finished' then
    -- İlk dönen oyuncu odayı lobiye çevirir; diğerleri aynı lobiye katılır.
    update emu_aa.rooms set status = 'lobby', match_id = null, updated_at = now() where id = p_room;
    update emu_aa.room_players set ready = false where room_id = p_room;
  end if;
  update emu_aa.room_players set last_seen = now() where room_id = p_room and user_id = auth.uid();
  return emu_aa._room_json(p_room);
end $$;

revoke all on function emu_aa.rematch(uuid) from public, anon;
grant execute on function emu_aa.rematch(uuid) to authenticated;
