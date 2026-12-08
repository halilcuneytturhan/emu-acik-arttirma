-- Gizlilik Politikası: abonelik doğrulama kayıtları, abonelik bittikten
-- 1 yıl sonra silinir. Gece temizliğine eklenir (öncekiyle aynı, + son satır).
--
-- Uygulama: Supabase → SQL Editor → bu dosyanın tamamını çalıştır.
create or replace function emu_aa.cleanup_old_data()
returns void language plpgsql security definer set search_path = emu_aa, public as $$
begin
  delete from emu_aa.rooms where created_at < now() - interval '30 days';
  delete from emu_aa.judge_cache where created_at < now() - interval '30 days';
  delete from emu_aa.reports where created_at < now() - interval '30 days';
  delete from auth.users
   where is_anonymous
     and coalesce(last_sign_in_at, created_at) < now() - interval '30 days';
  delete from emu_aa.subscriptions where expires_at < now() - interval '1 year';
end $$;

revoke all on function emu_aa.cleanup_old_data() from public, anon, authenticated;
