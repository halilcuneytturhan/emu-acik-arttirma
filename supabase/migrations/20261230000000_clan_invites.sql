-- Klana oyun içinden davet: klan üyesi, arkadaşını davet eder; arkadaşı
-- Klan ekranında daveti görüp tek dokunuşla katılır (kod yazmadan).
create table if not exists emu_aa.clan_invites (
  clan_id uuid not null references emu_aa.clans(id) on delete cascade,
  to_user uuid not null references auth.users(id) on delete cascade,
  from_user uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (clan_id, to_user)
);
alter table emu_aa.clan_invites enable row level security;

create or replace function emu_aa.clan_invite(p_user uuid)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare uid uuid := auth.uid(); cid uuid;
begin
  select clan_id into cid from emu_aa.clan_members where user_id = uid;
  if cid is null then raise exception 'not_in_clan'; end if;
  if not exists (select 1 from emu_aa.friend_links
      where status = 'accepted' and ((a = uid and b = p_user) or (a = p_user and b = uid))) then
    raise exception 'not_friend';
  end if;
  if exists (select 1 from emu_aa.clan_members where user_id = p_user and clan_id = cid) then
    return jsonb_build_object('status', 'already');
  end if;
  insert into emu_aa.clan_invites (clan_id, to_user, from_user) values (cid, p_user, uid)
    on conflict (clan_id, to_user) do update set from_user = excluded.from_user, created_at = now();
  return jsonb_build_object('status', 'sent');
end $$;

create or replace function emu_aa.clan_invites_mine()
returns jsonb language sql security definer set search_path = emu_aa, public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'clan', c.id, 'code', c.code, 'name', c.name, 'tag', c.tag,
    'from', coalesce((select nickname from emu_aa.clan_members m where m.user_id = i.from_user), '')
  ) order by i.created_at desc), '[]'::jsonb)
  from emu_aa.clan_invites i join emu_aa.clans c on c.id = i.clan_id
  where i.to_user = auth.uid() and i.created_at > now() - interval '7 days'
    and not exists (select 1 from emu_aa.clan_members m where m.user_id = auth.uid() and m.clan_id = c.id);
$$;

create or replace function emu_aa.clan_invite_dismiss(p_clan uuid)
returns void language sql security definer set search_path = emu_aa, public as $$
  delete from emu_aa.clan_invites where clan_id = p_clan and to_user = auth.uid();
$$;

revoke all on function emu_aa.clan_invite(uuid) from public, anon;
revoke all on function emu_aa.clan_invites_mine() from public, anon;
revoke all on function emu_aa.clan_invite_dismiss(uuid) from public, anon;
grant execute on function emu_aa.clan_invite(uuid) to authenticated;
grant execute on function emu_aa.clan_invites_mine() to authenticated;
grant execute on function emu_aa.clan_invite_dismiss(uuid) to authenticated;

-- Oda davetinde kategori ve mod da gider: davet kartında "Süper Lig · NORMAL".
create or replace function emu_aa._my_invites(p_uid uuid) returns jsonb
language sql stable security definer set search_path = emu_aa, public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', i.id, 'user', i.from_user, 'nickname', coalesce(p.nickname, '?'), 'room', i.room_code,
    'categoryId', r.category_id, 'mode', r.mode
  ) order by i.created_at desc), '[]'::jsonb)
  from emu_aa.room_invites i
  left join emu_aa.player_profiles p on p.user_id = i.from_user
  left join emu_aa.rooms r on r.code = i.room_code and r.status = 'lobby'
  where i.to_user = p_uid and i.created_at > now() - interval '10 minutes';
$$;
