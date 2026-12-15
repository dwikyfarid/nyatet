-- Dompet Pribadi (Des 2026): tiap anggota punya dompet sendiri dengan alur
-- yang sama (Belum dibagi → gelas → keluar). Baris pribadi HANYA terlihat
-- dan hanya bisa diubah oleh pemiliknya, termasuk oleh admin keluarga.
-- Additif: semua baris lama is_private = false (dompet keluarga).

begin;

-- ------------------------------------------------------------- kolom
alter table public.transactions add column is_private boolean not null default false;
alter table public.pocket_moves add column is_private boolean not null default false;
alter table public.budgets
  add column is_private    boolean not null default false,
  add column owner_user_id uuid default auth.uid(); -- null = baris lama (keluarga)

-- Setelan dompet pribadi (saldo awal, cutover) per pengguna.
create table public.private_settings (
  user_id    uuid not null default auth.uid(),
  family_id  uuid not null references public.families(id),
  key        text not null check (key in ('opening_balance','pocket_cutover','income_estimate')),
  value      text not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, key)
);
create trigger touch before insert or update on public.private_settings
  for each row execute function app.touch();

-- ------------------------------------------------------------- penjaga
-- Status pribadi & pemilik tidak boleh dipindah setelah dibuat (cegah bocor).
create function app.guard_private() returns trigger language plpgsql as $$
begin
  if new.is_private <> old.is_private then
    raise exception 'status pribadi tidak boleh diubah' using errcode = '42501';
  end if;
  -- if bertingkat: kolom pemilik hanya ada di tabelnya masing-masing.
  if tg_table_name = 'pocket_moves' then
    if new.member_user_id <> old.member_user_id then
      raise exception 'pemilik tidak boleh diubah' using errcode = '42501';
    end if;
  elsif tg_table_name = 'budgets' then
    if new.owner_user_id is distinct from old.owner_user_id then
      raise exception 'pemilik tidak boleh diubah' using errcode = '42501';
    end if;
  end if;
  return new;
end $$;
create trigger guard_private before update on public.transactions
  for each row execute function app.guard_private();
create trigger guard_private before update on public.pocket_moves
  for each row execute function app.guard_private();
create trigger guard_private before update on public.budgets
  for each row execute function app.guard_private();

-- Hapus baris pribadi boleh oleh pemiliknya sendiri (bukan hanya admin).
create or replace function app.guard_txn() returns trigger language plpgsql as $$
begin
  if tg_op = 'UPDATE' then
    if new.family_id <> old.family_id or new.member_user_id <> old.member_user_id
       or new.created_at <> old.created_at then
      raise exception 'kolom kepemilikan tidak boleh diubah' using errcode = '42501';
    end if;
    if new.is_deleted <> old.is_deleted and coalesce(app.my_role(), '') <> 'admin'
       and not old.is_private -- RLS txn_upd: baris pribadi hanya sampai ke pemiliknya
       and current_user = 'authenticated' then
      raise exception 'hanya admin yang boleh menghapus' using errcode = '42501';
    end if;
  else
    new.created_at := now();
  end if;
  return new;
end $$;

-- ------------------------------------------------------------- RLS
-- transactions
drop policy txn_read on public.transactions;
drop policy txn_ins  on public.transactions;
drop policy txn_upd  on public.transactions;
create policy txn_read on public.transactions for select to authenticated
  using (family_id = app.my_family()
         and (member_user_id = auth.uid()
              or (not is_private and app.my_role() = 'admin')));
create policy txn_ins on public.transactions for insert to authenticated
  with check (family_id = app.my_family()
              and (member_user_id = auth.uid()
                   or (not is_private and app.my_role() = 'admin' and member_user_id in
                       (select user_id from public.members where family_id = app.my_family()))));
create policy txn_upd on public.transactions for update to authenticated
  using (family_id = app.my_family()
         and ((is_private and member_user_id = auth.uid())
              or (not is_private and (app.my_role() = 'admin'
                  or (member_user_id = auth.uid() and created_at > now() - interval '7 days')))))
  with check (family_id = app.my_family());

-- pocket_moves
drop policy pm_read on public.pocket_moves;
drop policy pm_ins  on public.pocket_moves;
drop policy pm_upd  on public.pocket_moves;
create policy pm_read on public.pocket_moves for select to authenticated
  using (family_id = app.my_family()
         and ((is_private and member_user_id = auth.uid())
              or (not is_private and app.pockets_visible())));
create policy pm_ins on public.pocket_moves for insert to authenticated
  with check (family_id = app.my_family()
              and ((is_private and member_user_id = auth.uid())
                   or (not is_private and app.my_role() = 'admin')));
create policy pm_upd on public.pocket_moves for update to authenticated
  using (family_id = app.my_family()
         and ((is_private and member_user_id = auth.uid())
              or (not is_private and app.my_role() = 'admin')))
  with check (family_id = app.my_family());

-- budgets (gelas pribadi)
drop policy budgets_read on public.budgets;
drop policy budgets_ins  on public.budgets;
drop policy budgets_upd  on public.budgets;
create policy budgets_read on public.budgets for select to authenticated
  using (family_id = app.my_family()
         and (not is_private or owner_user_id = auth.uid()));
create policy budgets_ins on public.budgets for insert to authenticated
  with check (family_id = app.my_family()
              and ((is_private and owner_user_id = auth.uid())
                   or (not is_private and app.my_role() = 'admin')));
create policy budgets_upd on public.budgets for update to authenticated
  using (family_id = app.my_family()
         and ((is_private and owner_user_id = auth.uid())
              or (not is_private and app.my_role() = 'admin')))
  with check (family_id = app.my_family());

-- private_settings: hanya pemilik
alter table public.private_settings enable row level security;
grant select, insert, update on public.private_settings to authenticated;
create policy ps_own on public.private_settings for all to authenticated
  using (user_id = auth.uid() and family_id = app.my_family())
  with check (user_id = auth.uid() and family_id = app.my_family());

-- audit_log: admin tidak boleh membaca jejak transaksi pribadi orang lain.
drop policy audit_read on public.audit_log;
create policy audit_read on public.audit_log for select to authenticated
  using (family_id = app.my_family() and app.my_role() = 'admin'
         and (user_id = auth.uid()
              or not coalesce((after_json->>'is_private')::boolean, false)));

commit;
