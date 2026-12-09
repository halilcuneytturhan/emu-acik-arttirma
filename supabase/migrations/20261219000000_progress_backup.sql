-- İlerleme yedeği: elmas, karakterler, sezon kartı, seviyeler vb. telefondaki
-- kayıtların kopyası. Uygulama silinse ya da telefon değişse bile, oyuncu
-- taşıma koduyla ilerlemesini yeni cihaza alır.
create table if not exists emu_aa.progress_backups (
  user_id uuid primary key references auth.users(id) on delete cascade,
  data jsonb not null,
  transfer_code text unique,
  updated_at timestamptz not null default now()
);
alter table emu_aa.progress_backups enable row level security;
drop policy if exists progress_own on emu_aa.progress_backups;
create policy progress_own on emu_aa.progress_backups for select using (user_id = auth.uid());

create or replace function emu_aa.save_progress(p_data jsonb)
returns void
language plpgsql security definer set search_path = emu_aa, public
as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  if octet_length(p_data::text) > 512000 then raise exception 'too_large'; end if;
  insert into emu_aa.progress_backups (user_id, data, updated_at)
  values (auth.uid(), p_data, now())
  on conflict (user_id) do update set data = excluded.data, updated_at = now();
end $$;

-- Taşıma kodu: yoksa üretir. Ambiguous karakterler (0/O, 1/I) kullanılmaz.
create or replace function emu_aa.transfer_code()
returns text
language plpgsql security definer set search_path = emu_aa, public
as $$
declare
  v text;
  abc text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  select transfer_code into v from emu_aa.progress_backups where user_id = auth.uid();
  if not found then raise exception 'no_backup'; end if;
  if v is not null then return v; end if;
  loop
    v := '';
    for i in 1..10 loop
      v := v || substr(abc, 1 + floor(random() * length(abc))::int, 1);
    end loop;
    begin
      update emu_aa.progress_backups set transfer_code = v where user_id = auth.uid();
      return v;
    exception when unique_violation then
      -- tekrar dene
    end;
  end loop;
end $$;

-- Kodu kullan: yedek bu hesaba geçer, kod yenilenmek üzere silinir.
create or replace function emu_aa.claim_progress(p_code text)
returns jsonb
language plpgsql security definer set search_path = emu_aa, public
as $$
declare
  v_data jsonb;
  v_owner uuid;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  select user_id, data into v_owner, v_data from emu_aa.progress_backups
   where transfer_code = upper(replace(trim(p_code), '-', ''));
  if v_owner is null then raise exception 'bad_code'; end if;
  if v_owner <> auth.uid() then
    delete from emu_aa.progress_backups where user_id = auth.uid();
    update emu_aa.progress_backups set user_id = auth.uid(), transfer_code = null, updated_at = now()
     where user_id = v_owner;
  end if;
  return v_data;
end $$;

grant execute on function emu_aa.save_progress(jsonb) to authenticated;
grant execute on function emu_aa.transfer_code() to authenticated;
grant execute on function emu_aa.claim_progress(text) to authenticated;
