-- Yayıncı kodları: her yayıncının tek kodu; her kullanıcı bir kez bir kod
-- kullanabilir (kendi kodunu değil). Elmaslar cihaz cüzdanında tutulduğu için
-- sunucu yalnızca sayar; ödülü istemci sayıya göre verir:
--   kodu kullanan +20 elmas, yayıncı her yeni kullanım için +10 elmas.
create table if not exists emu_aa.creator_codes (
  code text primary key check (code ~ '^[A-Z0-9]{4,12}$'),
  owner uuid not null unique references auth.users(id) on delete cascade,
  claimed int not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists emu_aa.creator_redemptions (
  user_id uuid primary key references auth.users(id) on delete cascade,
  code text not null references emu_aa.creator_codes(code) on delete cascade,
  created_at timestamptz not null default now()
);
create index if not exists creator_redemptions_code on emu_aa.creator_redemptions(code);

alter table emu_aa.creator_codes enable row level security;
alter table emu_aa.creator_redemptions enable row level security;
-- Doğrudan erişim yok; yalnızca aşağıdaki fonksiyonlar.

-- Yayıncı kodu oluşturur (zaten varsa onu döner).
create or replace function emu_aa.create_creator_code(p_code text)
returns text language plpgsql security definer set search_path = emu_aa, public as $$
declare c text; mine text;
begin
  if auth.uid() is null then raise exception 'Oturum gerekli'; end if;
  select code into mine from emu_aa.creator_codes where owner = auth.uid();
  if mine is not null then return mine; end if;
  c := upper(trim(p_code));
  if c !~ '^[A-Z0-9]{4,12}$' then raise exception 'Kod 4-12 harf/rakam olmalı'; end if;
  if exists (select 1 from emu_aa.creator_codes where code = c) then raise exception 'Bu kod alınmış'; end if;
  insert into emu_aa.creator_codes(code, owner) values (c, auth.uid());
  return c;
end $$;

-- Bir yayıncı kodunu kullanır. true: ilk kez kullanıldı (ödül verilir).
create or replace function emu_aa.redeem_creator_code(p_code text)
returns boolean language plpgsql security definer set search_path = emu_aa, public as $$
declare c emu_aa.creator_codes;
begin
  if auth.uid() is null then raise exception 'Oturum gerekli'; end if;
  select * into c from emu_aa.creator_codes where code = upper(trim(p_code));
  if not found then raise exception 'Böyle bir yayıncı kodu yok'; end if;
  if c.owner = auth.uid() then raise exception 'Kendi kodunu kullanamazsın'; end if;
  if exists (select 1 from emu_aa.creator_redemptions where user_id = auth.uid()) then
    raise exception 'Zaten bir yayıncı kodu kullandın';
  end if;
  insert into emu_aa.creator_redemptions(user_id, code) values (auth.uid(), c.code);
  return true;
end $$;

-- Yayıncının kodu, toplam kullanım ve henüz ödüllendirilmemiş yeni kullanım;
-- çağrı yeni kullanımları "alındı" sayar.
create or replace function emu_aa.claim_creator_rewards()
returns jsonb language plpgsql security definer set search_path = emu_aa, public as $$
declare c emu_aa.creator_codes; total int;
begin
  select * into c from emu_aa.creator_codes where owner = auth.uid() for update;
  if not found then return null; end if;
  select count(*) into total from emu_aa.creator_redemptions where code = c.code;
  update emu_aa.creator_codes set claimed = total where code = c.code;
  return jsonb_build_object('code', c.code, 'total', total, 'new', greatest(0, total - c.claimed));
end $$;

revoke all on function emu_aa.create_creator_code(text) from public, anon;
revoke all on function emu_aa.redeem_creator_code(text) from public, anon;
revoke all on function emu_aa.claim_creator_rewards() from public, anon;
grant execute on function emu_aa.create_creator_code(text) to authenticated;
grant execute on function emu_aa.redeem_creator_code(text) to authenticated;
grant execute on function emu_aa.claim_creator_rewards() to authenticated;
