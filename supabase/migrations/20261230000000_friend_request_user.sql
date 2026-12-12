-- Lobide oyuncuya dokunup "Arkadaş ekle": takma ad yerine oyuncunun kimliğiyle
-- istek gönderir. Aynı adı kullanan başka biri yanlışlıkla eklenmez; karşı
-- tarafın arkadaş profili yoksa odadaki adıyla (boşsa kısa bir ekle) açılır.
-- Yalnız aynı odadaki oyuncuya gönderilebilir.

create or replace function emu_aa.friend_request_user(p_user uuid, p_room uuid)
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  st text;
  nick text;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if p_user is null or p_user = uid then raise exception 'self'; end if;
  if not exists (select 1 from emu_aa.room_players where room_id = p_room and user_id = uid)
     or not exists (select 1 from emu_aa.room_players where room_id = p_room and user_id = p_user) then
    raise exception 'not_in_room';
  end if;
  -- İki tarafın da arkadaş listesinde görünecek bir adı olsun.
  foreach nick in array array[uid::text, p_user::text] loop
    if not exists (select 1 from emu_aa.player_profiles where user_id = nick::uuid) then
      select left(btrim(nickname), 18) into st from emu_aa.room_players where room_id = p_room and user_id = nick::uuid;
      if char_length(coalesce(st, '')) < 2 then st := 'Oyuncu'; end if;
      if exists (select 1 from emu_aa.player_profiles where lower(nickname) = lower(st)) then
        st := left(st, 13) || '#' || left(replace(nick, '-', ''), 4);
      end if;
      insert into emu_aa.player_profiles (user_id, nickname) values (nick::uuid, st) on conflict do nothing;
    end if;
  end loop;
  st := null;
  select status into st from emu_aa.friend_links where a = uid and b = p_user;
  if st is not null then return jsonb_build_object('status', 'already'); end if;
  select status into st from emu_aa.friend_links where a = p_user and b = uid;
  if st = 'accepted' then return jsonb_build_object('status', 'already'); end if;
  if st = 'pending' then
    update emu_aa.friend_links set status = 'accepted' where a = p_user and b = uid;
    return jsonb_build_object('status', 'accepted');
  end if;
  if (select count(*) from emu_aa.friend_links where a = uid and status = 'pending') >= 30 then
    raise exception 'too_many_requests';
  end if;
  if (select count(*) from emu_aa.friend_links where (a = uid or b = uid) and status = 'accepted') >= 200 then
    raise exception 'too_many_friends';
  end if;
  insert into emu_aa.friend_links (a, b) values (uid, p_user);
  return jsonb_build_object('status', 'sent');
end $$;

revoke all on function emu_aa.friend_request_user(uuid, uuid) from public, anon;
grant execute on function emu_aa.friend_request_user(uuid, uuid) to authenticated;
