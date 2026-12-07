-- Oyuncu görünümü: seçilen para birimi ve rütbe.
-- Maçta en yüksek rütbeli oyuncunun parası herkesin ekranında görünür.
-- Takma ad gibi metin içerikleri istemcide süzülür; burada uzunluk ve karakter
-- sınırları sunucuda da uygulanır.

create table if not exists emu_aa.player_cosmetics (
  user_id uuid primary key references auth.users(id) on delete cascade,
  currency jsonb not null default '{"kind":"emu"}',
  rank int not null default 0,
  pro boolean not null default false,
  updated_at timestamptz not null default now()
);
alter table emu_aa.player_cosmetics enable row level security;

create or replace function emu_aa.set_cosmetics(p_currency jsonb, p_rank int, p_pro boolean)
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  k text := coalesce(p_currency->>'kind', 'emu');
  v jsonb;
begin
  if uid is null then raise exception 'Oturum yok'; end if;
  if k not in ('emu', 'tl', 'usd', 'eur', 'custom') then raise exception 'Geçersiz para birimi'; end if;
  v := jsonb_build_object('kind', k, 'note', coalesce((p_currency->>'note')::boolean, false));
  if k = 'custom' then
    if char_length(coalesce(p_currency->>'name', '')) not between 1 and 14
       or coalesce(p_currency->>'symbol', '') !~ '^[A-Za-zÇĞİÖŞÜçğıöşü0-9]{1,3}$' then
      raise exception 'Geçersiz para adı';
    end if;
    v := v || jsonb_build_object(
      'name', p_currency->>'name',
      'symbol', upper(p_currency->>'symbol'),
      'color', coalesce((p_currency->>'color')::bigint, 4293046330));
  end if;
  insert into emu_aa.player_cosmetics(user_id, currency, rank, pro, updated_at)
    values (uid, v, greatest(0, least(coalesce(p_rank, 0), 99)), coalesce(p_pro, false), now())
  on conflict (user_id) do update
    set currency = excluded.currency, rank = excluded.rank, pro = excluded.pro, updated_at = now();
end $$;

-- Maç görünümüne her insan oyuncunun para seçimi ve rütbesi eklenir.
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

revoke all on function emu_aa.set_cosmetics(jsonb, int, boolean) from public, anon;
grant execute on function emu_aa.set_cosmetics(jsonb, int, boolean) to authenticated;
