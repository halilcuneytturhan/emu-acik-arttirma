-- Hileye kapalı sıralama: puan artık telefonun söylediğine göre değil,
-- sunucunun kendi bitirdiği ve hakeminin (judge) karara bağladığı çevrimiçi
-- maçlardan verilir. Her maç her oyuncuya bir kez sayılır.
create table if not exists emu_aa.weekly_counted (
  match_id uuid not null references emu_aa.matches(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  primary key (match_id, user_id)
);
alter table emu_aa.weekly_counted enable row level security;

-- Eski, istemcinin sonucu bildirdiği fonksiyon kapatılır.
revoke execute on function emu_aa.report_match(text, boolean) from authenticated;
drop function if exists emu_aa.report_match(text, boolean);

create or replace function emu_aa.report_online(p_match uuid, p_name text)
returns void
language plpgsql security definer set search_path = emu_aa, public
as $$
declare
  m emu_aa.matches;
  v jsonb;
  v_seat int;
  v_won boolean;
  v_week text := to_char(now(), 'IYYY-IW');
  v_name text := left(coalesce(nullif(trim(p_name), ''), 'Oyuncu'), 24);
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  select * into m from emu_aa.matches where id = p_match;
  if not found or m.status <> 'finished' then return; end if;
  select (p->>'seat')::int into v_seat
    from jsonb_array_elements(m.players) p
   where p->>'user' = auth.uid()::text
   limit 1;
  if v_seat is null then return; end if;                 -- bu maçta oynamadı
  select verdict into v from emu_aa.match_results where match_id = p_match;
  if v is null then return; end if;                      -- hakem karar vermedi
  insert into emu_aa.weekly_counted (match_id, user_id) values (p_match, auth.uid())
    on conflict do nothing;
  if not found then return; end if;                      -- zaten sayıldı
  v_won := coalesce(v->'winners' @> to_jsonb(v_seat), false)
           and jsonb_array_length(v->'winners') = 1;     -- berabere galibiyet sayılmaz
  insert into emu_aa.weekly_scores (week, user_id, name, points, wins, matches)
  values (v_week, auth.uid(), v_name, case when v_won then 3 else 1 end, case when v_won then 1 else 0 end, 1)
  on conflict (week, user_id) do update
     set name = v_name,
         points = weekly_scores.points + case when v_won then 3 else 1 end,
         wins = weekly_scores.wins + case when v_won then 1 else 0 end,
         matches = weekly_scores.matches + 1,
         updated_at = now();
end $$;

grant execute on function emu_aa.report_online(uuid, text) to authenticated;
