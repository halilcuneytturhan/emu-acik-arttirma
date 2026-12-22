-- Uzaktan fotoğraf kapatma: ihlal bildirimi gelince fotoğraf, yeni sürüm
-- beklemeden (1.0.3 ve sonrası) baş harfli karta döner. Bir kez çalıştırılır.
--
-- Kapatmak:  insert into emu_aa.photo_blocks(key, note) values ('lionel_messi', 'e-posta 3 Ocak');
-- Kategori:  insert into emu_aa.photo_blocks(key, note) values ('football_legends.*', 'Apple');
-- Geri açmak: delete from emu_aa.photo_blocks where key = 'lionel_messi';
create table if not exists emu_aa.photo_blocks (
  key text primary key check (key ~ '^[a-z0-9_]+(\.([a-z0-9_]+|\*))?$'),
  note text not null default '',
  created_at timestamptz not null default now()
);
alter table emu_aa.photo_blocks enable row level security;
revoke all on emu_aa.photo_blocks from public, anon, authenticated;

-- Yalnız anahtarlar döner, not dönmez. Hiç online oynamayanlar (oturumsuz, anon)
-- da okuyabilsin diye public şemasındadır; emu_aa şeması anon'a kapalı kalır.
create or replace function public.emu_aa_photo_blocks()
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(b.key order by b.key), '[]'::jsonb) from emu_aa.photo_blocks b;
$$;
revoke all on function public.emu_aa_photo_blocks() from public;
grant execute on function public.emu_aa_photo_blocks() to anon, authenticated;
