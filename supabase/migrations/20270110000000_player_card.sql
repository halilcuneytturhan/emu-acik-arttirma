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
