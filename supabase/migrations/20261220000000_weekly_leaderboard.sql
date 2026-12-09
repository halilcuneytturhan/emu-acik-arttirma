-- Haftalık liderlik tablosu: kazanılan her maç +3, oynanan her maç +1 puan.
-- Hafta sunucu saatiyle (ISO hafta) hesaplanır. Telefondan bildirildiği için
-- haftalık üst sınır konur (aşırı değerler reddedilir).
create table if not exists emu_aa.weekly_scores (
  week text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  points int not null default 0,
  wins int not null default 0,
  matches int not null default 0,
  updated_at timestamptz not null default now(),
  primary key (week, user_id)
);
create index if not exists weekly_scores_rank on emu_aa.weekly_scores (week, points desc);
alter table emu_aa.weekly_scores enable row level security;
drop policy if exists weekly_read on emu_aa.weekly_scores;
create policy weekly_read on emu_aa.weekly_scores for select using (true);

create or replace function emu_aa.report_match(p_name text, p_won boolean)
returns void
language plpgsql security definer set search_path = emu_aa, public
as $$
declare
  v_week text := to_char(now(), 'IYYY-IW');
  v_name text := left(coalesce(nullif(trim(p_name), ''), 'Oyuncu'), 24);
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  insert into emu_aa.weekly_scores (week, user_id, name, points, wins, matches)
  values (v_week, auth.uid(), v_name, case when p_won then 3 else 1 end, case when p_won then 1 else 0 end, 1)
  on conflict (week, user_id) do update
     set name = v_name,
         points = weekly_scores.points + case when p_won then 3 else 1 end,
         wins = weekly_scores.wins + case when p_won then 1 else 0 end,
         matches = weekly_scores.matches + 1,
         updated_at = now()
   where weekly_scores.matches < 300
     and weekly_scores.updated_at < now() - interval '20 seconds';
end $$;

-- İlk 50 + benim sıram.
create or replace function emu_aa.weekly_top()
returns jsonb
language sql security definer set search_path = emu_aa, public
as $$
  with w as (
    select name, points, wins, user_id, rank() over (order by points desc, updated_at) as r
      from emu_aa.weekly_scores where week = to_char(now(), 'IYYY-IW')
  )
  select jsonb_build_object(
    'top', coalesce((select jsonb_agg(jsonb_build_object('r', r, 'name', name, 'points', points, 'wins', wins, 'me', user_id = auth.uid()) order by r)
                       from (select * from w order by r limit 50) t), '[]'::jsonb),
    'me', (select jsonb_build_object('r', r, 'points', points, 'wins', wins) from w where user_id = auth.uid())
  );
$$;

grant execute on function emu_aa.report_match(text, boolean) to authenticated;
grant execute on function emu_aa.weekly_top() to authenticated;
