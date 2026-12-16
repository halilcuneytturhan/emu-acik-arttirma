-- Aynı seçenekler sürekli geliyordu: sıra "en eski önce" sabit bir döngüydü,
-- 20-25 seçenekli kategorilerde aynı 10'lu gruplar dönüşümlü çıkıyordu ve pas
-- geçilenler havuzdan fiilen düşüyordu. Artık her oyunda tüm havuzdan rastgele
-- seçilir; yalnız bir önceki oyunda çıkanlar (başka seçenek kaldıkça) sona atılır.

create or replace function emu_aa._pick_lots(p_cat text, p_players int)
returns text[] language plpgsql security definer set search_path = emu_aa, public as $$
declare
  need int := p_players * 5;
  v text[] := '{}';
  more text[];
  g record;
  uid uuid := auth.uid();
  last_game timestamptz;
begin
  select max(last_seen) into last_game from emu_aa._lot_history(p_cat, uid);
  create temp table if not exists _lot_rank (item text primary key, r int, t timestamptz, k double precision) on commit drop;
  delete from _lot_rank where true;
  insert into _lot_rank (item, r, t, k)
    select i.id,
           -- Yalnız bir önceki oyunda çıkanlar sona atılır; gerisi tamamen rastgele.
           case when h.item is not null and h.last_seen = last_game then 1 else 0 end,
           null,
           random()
    from emu_aa.catalog_items i
    left join emu_aa._lot_history(p_cat, uid) h on h.item = i.id
    where i.category_id = p_cat;

  -- Tarif kategorileri (Burger Ustası…): her oyuncu başına her yuvadan bir malzeme.
  if p_cat like 'recipe\_%' then
    for g in select distinct role from emu_aa.catalog_items where category_id = p_cat and role is not null loop
      select coalesce(array_agg(id), '{}') into more from (
        select i.id from emu_aa.catalog_items i join _lot_rank k on k.item = i.id
        where i.category_id = p_cat and i.role = g.role and not (i.id = any(v))
        order by k.r, k.t nulls first, k.k limit p_players) x;
      v := v || more;
    end loop;
  elsif (select count(*) from emu_aa.catalog_items
      where category_id = p_cat and role in ('GK', 'CB', 'FB', 'DM', 'CM', 'AM', 'W', 'FW')) >= need then
    for g in
      select * from (values
        (array['GK'], 1), (array['CB', 'FB'], 1), (array['DM', 'CM', 'AM', 'W'], 2), (array['FW'], 1)
      ) t(roles, per)
    loop
      select coalesce(array_agg(id), '{}') into more from (
        select i.id from emu_aa.catalog_items i join _lot_rank k on k.item = i.id
        where i.category_id = p_cat and i.role = any(g.roles) and not (i.id = any(v))
        order by k.r, k.t nulls first, k.k limit g.per * p_players) x;
      v := v || more;
    end loop;
  end if;
  select coalesce(array_agg(item), '{}') into more from (
    select k.item from _lot_rank k
    where not (k.item = any(v))
    order by k.r, k.t nulls first, k.k
    limit greatest(0, need - coalesce(array_length(v, 1), 0))) x;
  v := v || more;
  -- Sıra karışık: kaleciler hep başta gelmesin.
  select array_agg(x order by random()) into v from unnest(v) x;
  return v;
end;
$$;

revoke all on function emu_aa._pick_lots(text, int) from public, anon, authenticated;
