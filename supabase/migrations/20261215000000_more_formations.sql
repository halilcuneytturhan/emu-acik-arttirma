-- Yeni halısaha dizilişleri: 2-2 Kare, 3-1 Duvar, 1-3 Kanat.
-- Diziliş oyuncunun kaydında tutulur; değişince elle yapılan yerleşim
-- sıfırlanır ve herkes aynı kuralla oyuncuları yeni mevkilere dizer.

create or replace function emu_aa.set_formation(p_match uuid, p_formation text)
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare m emu_aa.matches; seat int;
begin
  if p_formation not in ('1-2-1', '2-1-1', '1-1-2', '2-2', '3-1', '1-3') then raise exception 'Geçersiz diziliş'; end if;
  select * into m from emu_aa.matches where id = p_match for update;
  if not found then raise exception 'Maç bulunamadı'; end if;
  if m.status <> 'playing' then raise exception 'Maç bitti; diziliş artık değişmez'; end if;
  seat := emu_aa._seat_of(m, auth.uid());
  if seat is null then raise exception 'Bu maçın oyuncusu değilsin'; end if;
  update emu_aa.matches
    set players = jsonb_set(players, array[seat::text], (players->seat) - 'lineup' || jsonb_build_object('formation', p_formation)),
        updated_at = now()
    where id = p_match;
end $$;

revoke all on function emu_aa.set_formation(uuid, text) from public, anon;
grant execute on function emu_aa.set_formation(uuid, text) to authenticated;
