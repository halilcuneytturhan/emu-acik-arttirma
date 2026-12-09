-- Kişiye özel günlük görevler.
-- Her oyuncuya her gün havuzdan rastgele 3 görev atanır (aynı olaydan iki görev gelmez).
-- İlerleme ve ödül alma sunucuda tutulur: aynı görevin ödülü iki kez alınamaz.
-- Gün Türkiye saatine göre değişir.

create table if not exists emu_aa.mission_pool (
  id text primary key,
  text text not null,
  goal int not null check (goal > 0),
  gems int not null check (gems >= 0),
  event text not null check (event in ('match', 'win', 'sport', 'online', 'bots')),
  active boolean not null default true
);
alter table emu_aa.mission_pool enable row level security;

insert into emu_aa.mission_pool (id, text, goal, gems, event) values
  ('m3', '3 maç oyna', 3, 20, 'match'),
  ('m5', '5 maç oyna', 5, 35, 'match'),
  ('w1', '1 maç kazan', 1, 15, 'win'),
  ('w2', '2 maç kazan', 2, 30, 'win'),
  ('w3', '3 maç kazan', 3, 45, 'win'),
  ('s1', 'Bir spor maçı oyna', 1, 15, 'sport'),
  ('s3', '3 spor maçı oyna', 3, 30, 'sport'),
  ('o1', 'Arkadaşlarınla 1 maç oyna', 1, 25, 'online'),
  ('b2', 'Botlara karşı 2 maç oyna', 2, 20, 'bots')
on conflict (id) do update
  set text = excluded.text, goal = excluded.goal, gems = excluded.gems, event = excluded.event;

create table if not exists emu_aa.user_missions (
  user_id uuid not null references auth.users(id) on delete cascade,
  day date not null,
  mission_id text not null references emu_aa.mission_pool(id),
  slot int not null,
  progress int not null default 0,
  claimed_at timestamptz,
  primary key (user_id, day, mission_id)
);
create index if not exists user_missions_day on emu_aa.user_missions (day);
alter table emu_aa.user_missions enable row level security;
drop policy if exists user_missions_own on emu_aa.user_missions;
create policy user_missions_own on emu_aa.user_missions for select using (user_id = auth.uid());

create or replace function emu_aa._mission_day()
returns date language sql stable as $$
  select (now() at time zone 'Europe/Istanbul')::date;
$$;

-- Bugünün görevleri yoksa oluşturur.
create or replace function emu_aa._ensure_missions(p_uid uuid)
returns void
language plpgsql security definer set search_path = emu_aa, public
as $$
declare
  v_day date := emu_aa._mission_day();
begin
  if exists (select 1 from emu_aa.user_missions where user_id = p_uid and day = v_day) then
    return;
  end if;
  -- Her olaydan rastgele bir görev, sonra olaylardan rastgele 3 tanesi.
  insert into emu_aa.user_missions (user_id, day, mission_id, slot)
  select p_uid, v_day, id, row_number() over ()
    from (
      select id from (
        select distinct on (event) id, event
          from emu_aa.mission_pool
         where active
         order by event, random()
      ) one_per_event
      order by random()
      limit 3
    ) picked
  on conflict do nothing;
  -- Bu oyuncunun 14 günden eski kayıtları silinir.
  delete from emu_aa.user_missions where user_id = p_uid and day < v_day - 14;
end $$;

create or replace function emu_aa._missions_json(p_uid uuid)
returns jsonb
language sql security definer set search_path = emu_aa, public
as $$
  select jsonb_build_object(
    'day', emu_aa._mission_day(),
    'missions', coalesce(jsonb_agg(jsonb_build_object(
      'id', p.id, 'text', p.text, 'goal', p.goal, 'gems', p.gems, 'event', p.event,
      'progress', least(u.progress, p.goal), 'claimed', u.claimed_at is not null
    ) order by u.slot), '[]'::jsonb)
  )
  from emu_aa.user_missions u
  join emu_aa.mission_pool p on p.id = u.mission_id
  where u.user_id = p_uid and u.day = emu_aa._mission_day();
$$;

-- Bugünün kişisel görevleri.
create or replace function emu_aa.my_missions()
returns jsonb
language plpgsql security definer set search_path = emu_aa, public
as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  perform emu_aa._ensure_missions(auth.uid());
  return emu_aa._missions_json(auth.uid());
end $$;

-- Maç bitti: olaylara uyan görevler 1 ilerler. Çok sık çağrı yok sayılır.
create or replace function emu_aa.mission_event(p_events text[])
returns jsonb
language plpgsql security definer set search_path = emu_aa, public
as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  perform emu_aa._ensure_missions(auth.uid());
  update emu_aa.user_missions u
     set progress = least(u.progress + 1, p.goal)
    from emu_aa.mission_pool p
   where p.id = u.mission_id
     and u.user_id = auth.uid()
     and u.day = emu_aa._mission_day()
     and u.claimed_at is null
     and p.event = any (p_events);
  return emu_aa._missions_json(auth.uid());
end $$;

-- Ödülü al: tamamlanmış ve alınmamışsa işaretler, kazanılan elması döner (yoksa 0).
create or replace function emu_aa.claim_mission(p_id text)
returns int
language plpgsql security definer set search_path = emu_aa, public
as $$
declare
  v_gems int;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  update emu_aa.user_missions u
     set claimed_at = now()
    from emu_aa.mission_pool p
   where p.id = u.mission_id
     and u.user_id = auth.uid()
     and u.day = emu_aa._mission_day()
     and u.mission_id = p_id
     and u.claimed_at is null
     and u.progress >= p.goal
  returning p.gems into v_gems;
  return coalesce(v_gems, 0);
end $$;

revoke all on function emu_aa._ensure_missions(uuid) from public;
revoke all on function emu_aa._missions_json(uuid) from public;
revoke all on function emu_aa.my_missions() from public;
revoke all on function emu_aa.mission_event(text[]) from public;
revoke all on function emu_aa.claim_mission(text) from public;
grant execute on function emu_aa.my_missions() to authenticated;
grant execute on function emu_aa.mission_event(text[]) to authenticated;
grant execute on function emu_aa.claim_mission(text) to authenticated;
