-- Kullanıcının online verilerini silmesi ve eski maçların otomatik temizliği.
-- (App Store 5.1.1 / Google Play "veri silme" şartı; Gizlilik Politikası'ndaki
--  saklama süreleriyle aynı.)
--
-- Uygulama: Supabase → SQL Editor → bu dosyanın tamamını çalıştır.

-- 1) "Online verilerimi sil": kullanıcının bulunduğu odalar (maçlar, teklifler,
--    sonuçlar cascade ile) ve anonim hesabı silinir. Odalar arkadaş arası ve
--    geçicidir; aynı odadaki diğer oyuncuların o maç kaydı da birlikte silinir.
create or replace function emu_aa.delete_my_data()
returns void language plpgsql security definer set search_path = emu_aa, public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not_authenticated';
  end if;
  delete from emu_aa.rooms
   where host = uid
      or id in (select room_id from emu_aa.room_players where user_id = uid);
  delete from emu_aa.room_players where user_id = uid;
  delete from emu_aa.match_actions where user_id = uid;
  delete from auth.users where id = uid;
end $$;

revoke all on function emu_aa.delete_my_data() from public, anon;
grant execute on function emu_aa.delete_my_data() to authenticated;

-- 2) Saklama süresi: 30 günden eski odalar (ve cascade ile maçları) ile
--    30 gündür giriş yapmamış anonim hesaplar silinir.
create or replace function emu_aa.cleanup_old_data()
returns void language plpgsql security definer set search_path = emu_aa, public as $$
begin
  delete from emu_aa.rooms where created_at < now() - interval '30 days';
  delete from emu_aa.judge_cache where created_at < now() - interval '30 days';
  delete from auth.users
   where is_anonymous
     and coalesce(last_sign_in_at, created_at) < now() - interval '30 days';
end $$;

revoke all on function emu_aa.cleanup_old_data() from public, anon, authenticated;

-- Her gece 03:30 (UTC) çalışır.
create extension if not exists pg_cron;
select cron.unschedule(jobid) from cron.job where jobname = 'emu_aa_cleanup';
select cron.schedule('emu_aa_cleanup', '30 3 * * *', 'select emu_aa.cleanup_old_data()');
