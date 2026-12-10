-- Açık artırma sonrası çevrimiçi spor maçının kesin sonucu.
-- İki telefon da sonucu bildirir; İLK bildirilen kalıcıdır ve ikisi de onu gösterir.
-- Böylece bağlantı kopsa bile "iki taraf da kazandı" durumu olmaz.
create table if not exists emu_aa.game_results (
  match_id uuid not null references emu_aa.matches(id) on delete cascade,
  round int not null default 0,
  host_pts int not null,
  guest_pts int not null,
  reason text not null check (reason in ('final', 'disconnect', 'noshow')),
  reported_by uuid not null,
  created_at timestamptz not null default now(),
  primary key (match_id, round)
);

alter table emu_aa.game_results enable row level security;
-- Doğrudan okuma/yazma yok; yalnız aşağıdaki fonksiyon.
revoke all on emu_aa.game_results from anon, authenticated;

create or replace function emu_aa.settle_game(
  p_match uuid, p_round int, p_host int, p_guest int, p_reason text
) returns jsonb
language plpgsql
security definer
set search_path = emu_aa, public
as $$
declare
  v_uid uuid := auth.uid();
  r emu_aa.game_results;
begin
  if v_uid is null then
    raise exception 'auth required' using errcode = '42501';
  end if;
  -- Yalnız bu maçın oyuncuları bildirebilir.
  if not exists (
    select 1 from emu_aa.matches m, jsonb_array_elements(m.players) p
    where m.id = p_match and (p->>'user')::uuid = v_uid
  ) then
    raise exception 'not a player' using errcode = '42501';
  end if;
  if p_reason not in ('final', 'disconnect', 'noshow') then
    raise exception 'bad reason' using errcode = '22023';
  end if;
  insert into emu_aa.game_results (match_id, round, host_pts, guest_pts, reason, reported_by)
  values (p_match, greatest(0, p_round), greatest(0, least(p_host, 100000)), greatest(0, least(p_guest, 100000)), p_reason, v_uid)
  on conflict (match_id, round) do nothing;
  select * into r from emu_aa.game_results where match_id = p_match and round = greatest(0, p_round);
  return jsonb_build_object('host', r.host_pts, 'guest', r.guest_pts, 'reason', r.reason);
end;
$$;

revoke all on function emu_aa.settle_game(uuid, int, int, int, text) from public, anon;
grant execute on function emu_aa.settle_game(uuid, int, int, int, text) to authenticated;
