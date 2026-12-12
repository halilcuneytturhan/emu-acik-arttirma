-- Çevrimiçi maçlarda çeşitlilik: açık artırmaya önce oyuncunun bu kategoride
-- hiç görmediği seçenekler çıkar, sonra en uzun süredir görmedikleri; kimsenin
-- almadığı (pas geçilen) seçenekler en sona kalır. Geçmiş, oyuncunun önceki
-- maçlarından (matches + match_secrets) okunur; ayrıca kayıt tutulmaz.
-- Futbolda mevki kuralı (her oyuncuya 1 kaleci, 1 defans, 2 orta, 1 forvet) aynen geçerli.

create or replace function emu_aa._lot_history(p_cat text, p_uid uuid)
returns table (item text, last_seen timestamptz, passed boolean)
language sql stable security definer set search_path = emu_aa, public as $$
  with mine as (
    select m.created_at, m.unsold, m.lot_index, m.sales, s.lots
    from emu_aa.matches m join emu_aa.match_secrets s on s.match_id = m.id
    where p_uid is not null and m.category_id = p_cat
      and m.players @> jsonb_build_array(jsonb_build_object('user', p_uid))
  ), shown as (
    select l.item, mine.created_at,
           (l.idx - 1) = any(mine.unsold) as unsold,
           exists (select 1 from jsonb_array_elements(mine.sales) x where x->>'item' = l.item) as sold
    from mine, unnest(mine.lots) with ordinality l(item, idx)
    where l.idx - 1 <= mine.lot_index
  )
  select item, max(created_at), bool_or(unsold) and not bool_or(sold)
  from shown group by item;
$$;

create or replace function emu_aa._pick_lots(p_cat text, p_players int)
returns text[] language plpgsql security definer set search_path = emu_aa, public as $$
declare
  need int := p_players * 5;
  v text[] := '{}';
  more text[];
  g record;
  uid uuid := auth.uid();
begin
  create temp table if not exists _lot_rank (item text primary key, r int, t timestamptz, k double precision) on commit drop;
  delete from _lot_rank where true;  -- Supabase pg_safeupdate WHERE ister
  insert into _lot_rank (item, r, t, k)
    select i.id,
           case when h.item is null then 0 when h.passed then 2 else 1 end,
           h.last_seen,
           random()
    from emu_aa.catalog_items i
    left join emu_aa._lot_history(p_cat, uid) h on h.item = i.id
    where i.category_id = p_cat;

  if (select count(*) from emu_aa.catalog_items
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
revoke all on function emu_aa._lot_history(text, uuid) from public, anon, authenticated;
