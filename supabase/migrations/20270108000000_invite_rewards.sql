-- Davet ödülü: oyuncu davet kodunu paylaşır, yeni oyuncu kodu girince ikisi de
-- 25 elmas alır. Uygulama: Supabase → SQL Editor → bu dosyanın tamamını çalıştır.
--  * Kodu yalnız hesabı en çok 7 günlük olan oyuncu, bir kez kullanabilir.
--  * Davet eden en çok 10 arkadaş için ödül alır (elmas kasılmasın).
create table if not exists emu_aa.invite_codes (
  user_id uuid primary key references auth.users(id) on delete cascade,
  code text not null unique,
  created_at timestamptz not null default now()
);
create table if not exists emu_aa.invite_uses (
  id bigint generated always as identity primary key,
  inviter uuid not null references auth.users(id) on delete cascade,
  invitee uuid unique references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  claimed_at timestamptz
);
create index if not exists invite_uses_inviter on emu_aa.invite_uses (inviter);
-- Tablolara doğrudan erişim yok; yalnız aşağıdaki işlevler kullanılır.
alter table emu_aa.invite_codes enable row level security;
alter table emu_aa.invite_uses enable row level security;

-- Kendi kodum (yoksa üretilir) ve kaç arkadaşın katıldığı.
create or replace function emu_aa.my_invite()
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  v_code text;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select code into v_code from emu_aa.invite_codes where user_id = uid;
  while v_code is null loop
    -- Karışan harf yok: md5 yalnız 0-9 ve a-f verir.
    insert into emu_aa.invite_codes (user_id, code)
    values (uid, upper(substr(md5(gen_random_uuid()::text), 1, 7)))
    on conflict do nothing;
    select code into v_code from emu_aa.invite_codes where user_id = uid;
  end loop;
  return jsonb_build_object(
    'code', v_code,
    'joined', (select count(*) from emu_aa.invite_uses where inviter = uid),
    'used', exists (select 1 from emu_aa.invite_uses where invitee = uid));
end $$;

-- Yeni oyuncu arkadaşının kodunu girer. Dönen değer: verilen elmas.
create or replace function emu_aa.use_invite(p_code text)
returns int language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  v_inviter uuid;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select user_id into v_inviter from emu_aa.invite_codes where code = upper(trim(p_code));
  if v_inviter is null then raise exception 'not_found'; end if;
  if v_inviter = uid then raise exception 'own_code'; end if;
  if exists (select 1 from emu_aa.invite_uses where invitee = uid) then raise exception 'already_used'; end if;
  if exists (select 1 from emu_aa.invite_uses where inviter = uid and invitee = v_inviter)
     or not exists (select 1 from auth.users where id = uid and created_at > now() - interval '7 days') then
    raise exception 'not_new';
  end if;
  insert into emu_aa.invite_uses (inviter, invitee) values (v_inviter, uid) on conflict do nothing;
  if not found then raise exception 'already_used'; end if;
  return 25;
end $$;

-- Davet eden, katılan arkadaşların ödülünü alır. Dönen değer: verilen elmas.
create or replace function emu_aa.claim_invites()
returns int language plpgsql security definer set search_path = emu_aa, public as $$
declare
  uid uuid := auth.uid();
  v_done int;
  v_n int;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  -- Aynı anda iki istek ödülü iki kez vermesin.
  perform 1 from emu_aa.invite_codes where user_id = uid for update;
  select count(*) into v_done from emu_aa.invite_uses where inviter = uid and claimed_at is not null;
  update emu_aa.invite_uses set claimed_at = now()
   where id in (select id from emu_aa.invite_uses
                 where inviter = uid and claimed_at is null
                 order by id limit greatest(0, 10 - v_done));
  get diagnostics v_n = row_count;
  return v_n * 25;
end $$;

revoke all on function emu_aa.my_invite() from public, anon;
revoke all on function emu_aa.use_invite(text) from public, anon;
revoke all on function emu_aa.claim_invites() from public, anon;
grant execute on function emu_aa.my_invite() to authenticated;
grant execute on function emu_aa.use_invite(text) to authenticated;
grant execute on function emu_aa.claim_invites() to authenticated;
