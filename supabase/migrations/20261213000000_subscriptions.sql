-- EMU Pro abonelikleri: mağaza makbuzu sunucuda (verify-purchase fonksiyonu)
-- doğrulanır, sonuç burada tutulur. İstemci bu tabloya yazamaz; yalnız kendi
-- satırlarını okuyabilir.
--
-- Uygulama: Supabase → SQL Editor → bu dosyanın tamamını çalıştır.

create table if not exists emu_aa.subscriptions (
  platform     text not null check (platform in ('ios', 'android')),
  -- iOS: originalTransactionId, Android: purchaseToken (abonelik boyunca sabit).
  original_id  text not null,
  user_id      uuid references auth.users(id) on delete set null,
  product_id   text not null,
  expires_at   timestamptz not null,
  active       boolean not null default false,
  environment  text,
  updated_at   timestamptz not null default now(),
  primary key (platform, original_id)
);

create index if not exists subscriptions_user_idx on emu_aa.subscriptions (user_id);

alter table emu_aa.subscriptions enable row level security;

drop policy if exists subscriptions_read_own on emu_aa.subscriptions;
create policy subscriptions_read_own on emu_aa.subscriptions
  for select to authenticated using (user_id = auth.uid());

grant select on emu_aa.subscriptions to authenticated;
