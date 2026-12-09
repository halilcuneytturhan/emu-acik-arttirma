-- Elmas paketi satın alımları: mağazada doğrulanan her işlem bir kez kaydedilir.
-- Aynı işlem ikinci kez gelirse (yeniden deneme, geri yükleme) elmas tekrar verilmez.
-- Yalnız sunucu (verify-purchase, service role) yazar/okur.
create table if not exists emu_aa.gem_purchases (
  platform text not null,
  transaction_id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  product_id text not null,
  gems int not null,
  environment text,
  created_at timestamptz not null default now(),
  primary key (platform, transaction_id)
);
create index if not exists gem_purchases_user on emu_aa.gem_purchases (user_id);
alter table emu_aa.gem_purchases enable row level security;
