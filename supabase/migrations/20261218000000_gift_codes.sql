-- Hediye kodları: biri mağazadan "hediye elmas" satın alır, sunucu (verify-purchase)
-- ödemeyi doğrulayıp tek kullanımlık bir kod üretir. Kodu alan kişi
-- redeem_gift ile bir kez kullanır. Elmaslar ödenmiş bir işlemden geldiği
-- için telefondaki bakiyeyle hile yapılamaz.
create table if not exists emu_aa.gift_codes (
  code text primary key,
  gems int not null check (gems > 0),
  from_user uuid not null references auth.users(id) on delete cascade,
  platform text not null,
  transaction_id text not null,
  created_at timestamptz not null default now(),
  redeemed_by uuid references auth.users(id) on delete set null,
  redeemed_at timestamptz,
  unique (platform, transaction_id)
);
create index if not exists gift_codes_from on emu_aa.gift_codes (from_user);
alter table emu_aa.gift_codes enable row level security;

-- Gönderen kendi kodlarını görebilir (paylaşmayı unutursa tekrar bulsun).
drop policy if exists gift_codes_own on emu_aa.gift_codes;
create policy gift_codes_own on emu_aa.gift_codes for select using (from_user = auth.uid());

-- Kodu kullan: bir kez, kendi kodunu değil. Dönen değer: verilen elmas.
create or replace function emu_aa.redeem_gift(p_code text)
returns int
language plpgsql
security definer
set search_path = emu_aa, public
as $$
declare
  v_gems int;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  update emu_aa.gift_codes
     set redeemed_by = auth.uid(), redeemed_at = now()
   where code = upper(trim(p_code))
     and redeemed_by is null
     and from_user <> auth.uid()
  returning gems into v_gems;
  if v_gems is null then
    if exists (select 1 from emu_aa.gift_codes where code = upper(trim(p_code)) and from_user = auth.uid()) then
      raise exception 'own_code';
    elsif exists (select 1 from emu_aa.gift_codes where code = upper(trim(p_code))) then
      raise exception 'already_used';
    end if;
    raise exception 'not_found';
  end if;
  return v_gems;
end $$;
revoke all on function emu_aa.redeem_gift(text) from public;
grant execute on function emu_aa.redeem_gift(text) to authenticated;
