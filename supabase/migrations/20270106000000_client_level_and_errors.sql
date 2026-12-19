-- 1) Sürüm uyumu: eski sürümün tanımadığı kategoriler.
--    Yeni sürümler her istekte "x-emu-level" başlığı gönderir (lib/app/config.dart).
--    Başlık yoksa uygulama 1.0'dır (seviye 0). Tanımadığı kategorili odaya
--    girmeye çalışan eski sürüm çökmek yerine "güncelle" mesajı görür.
-- 2) Güncelleme uyarısı: emu_aa.app_release.latest_level.
-- 3) Hata kayıtları: emu_aa.client_errors (kullanıcı kimliği tutulmaz, 30 gün).
--
-- Supabase > SQL Editor > dosyanın tamamını çalıştır. Tekrar çalıştırmak zararsızdır.
begin;

-- ------------------------------------------------------------ sürüm seviyesi
alter table emu_aa.catalog_categories add column if not exists min_level int not null default 0;
alter table emu_aa.room_players add column if not exists app_level int not null default 0;
update emu_aa.catalog_categories set min_level = 2
  where id in ('turkish_rappers', 'foreign_rappers', 'console_games', 'mobile_games');

create or replace function emu_aa._client_level()
returns int language plpgsql stable set search_path = emu_aa, public as $$
declare v text;
begin
  v := nullif(current_setting('request.headers', true), '')::json ->> 'x-emu-level';
  if v ~ '^[0-9]{1,6}$' then return v::int; end if;
  return 0;
exception when others then
  return 0;
end $$;
revoke all on function emu_aa._client_level() from public, anon, authenticated;

-- Odaya giren oyuncunun seviyesi; kategoriyi tanımıyorsa giremez.
create or replace function emu_aa._room_player_level()
returns trigger language plpgsql security definer set search_path = emu_aa, public as $$
declare need int;
begin
  if tg_op = 'INSERT' then
    new.app_level := emu_aa._client_level();
    select c.min_level into need from emu_aa.rooms r
      join emu_aa.catalog_categories c on c.id = r.category_id where r.id = new.room_id;
    if coalesce(need, 0) > new.app_level then
      raise exception 'Bu kategori için uygulamayı App Store''dan güncellemelisin.';
    end if;
  elsif new.user_id = auth.uid() then
    -- Odadayken uygulamasını güncelleyip dönen oyuncu.
    new.app_level := greatest(old.app_level, emu_aa._client_level());
  end if;
  return new;
end $$;
revoke all on function emu_aa._room_player_level() from public, anon, authenticated;
drop trigger if exists room_player_level on emu_aa.room_players;
create trigger room_player_level before insert or update on emu_aa.room_players
  for each row execute function emu_aa._room_player_level();

-- Oda sahibi, odadaki eski sürümün tanımadığı kategoriye geçemez.
create or replace function emu_aa._room_category_level()
returns trigger language plpgsql security definer set search_path = emu_aa, public as $$
declare need int;
begin
  select min_level into need from emu_aa.catalog_categories where id = new.category_id;
  if coalesce(need, 0) > 0 and exists (
    select 1 from emu_aa.room_players p
      where p.room_id = new.id and p.user_id is distinct from auth.uid() and p.app_level < need
  ) then
    raise exception 'Odadaki bir oyuncunun uygulaması eski. Bu kategori için güncellemesi gerekiyor.';
  end if;
  return new;
end $$;
revoke all on function emu_aa._room_category_level() from public, anon, authenticated;
drop trigger if exists room_category_level on emu_aa.rooms;
create trigger room_category_level before update of category_id on emu_aa.rooms
  for each row when (old.category_id is distinct from new.category_id)
  execute function emu_aa._room_category_level();

-- --------------------------------------------------------- güncelleme uyarısı
-- Yeni sürüm mağazada YAYINA GİRDİKTEN sonra:
--   update emu_aa.app_release set latest_level = <config.dart'taki level>;
create table if not exists emu_aa.app_release (
  id int primary key default 1 check (id = 1),
  latest_level int not null
);
alter table emu_aa.app_release enable row level security;
revoke all on emu_aa.app_release from public, anon, authenticated;
insert into emu_aa.app_release(id, latest_level) values (1, 2) on conflict (id) do nothing;

create or replace function emu_aa.app_status()
returns jsonb language sql stable security definer set search_path = emu_aa, public as $$
  select jsonb_build_object('latest', latest_level) from emu_aa.app_release where id = 1;
$$;
revoke all on function emu_aa.app_status() from public, anon;
grant execute on function emu_aa.app_status() to authenticated;

-- ------------------------------------------------------------- hata kayıtları
create table if not exists emu_aa.client_errors (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  version text not null,
  platform text not null,
  kind text not null,
  message text not null,
  stack text not null
);
create index if not exists client_errors_created on emu_aa.client_errors(created_at);
alter table emu_aa.client_errors enable row level security;
revoke all on emu_aa.client_errors from public, anon, authenticated;

create or replace function emu_aa.log_client_error(
  p_version text, p_platform text, p_kind text, p_message text, p_stack text)
returns void language plpgsql security definer set search_path = emu_aa, public as $$
begin
  if auth.uid() is null then raise exception 'Oturum gerekli'; end if;
  delete from emu_aa.client_errors where created_at < now() - interval '30 days';
  -- Tabloyu doldurmaya karşı toplam günlük sınır.
  if (select count(*) from emu_aa.client_errors where created_at > now() - interval '1 day') >= 500 then
    return;
  end if;
  insert into emu_aa.client_errors(version, platform, kind, message, stack) values (
    left(coalesce(p_version, ''), 20), left(coalesce(p_platform, ''), 20), left(coalesce(p_kind, ''), 20),
    left(coalesce(p_message, ''), 500), left(coalesce(p_stack, ''), 6000));
end $$;
revoke all on function emu_aa.log_client_error(text, text, text, text, text) from public, anon;
grant execute on function emu_aa.log_client_error(text, text, text, text, text) to authenticated;

-- Hata gelmese de 30 günü dolan kayıtlar her gece silinir.
do $$ begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'emu_aa_client_errors';
    perform cron.schedule('emu_aa_client_errors', '40 3 * * *',
      'delete from emu_aa.client_errors where created_at < now() - interval ''30 days''');
  end if;
end $$;

commit;
