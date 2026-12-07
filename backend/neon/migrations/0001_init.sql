-- Nyatet backend di Neon: skema, RLS, RPC keluarga/undangan.
-- Dijalankan sebagai pemilik database (neondb_owner). Klien memakai role
-- `authenticated` lewat Neon Data API; auth.uid() = sub JWT Neon Auth.
-- Aturan: tidak ada DELETE fisik (soft delete via is_deleted), peran via RLS.

begin;

create schema if not exists app; -- fungsi bantu, tidak diekspos Data API
revoke all on schema app from public;
grant usage on schema app to authenticated;

-- ---------------------------------------------------------------- tabel
create table public.families (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (length(trim(name)) between 1 and 60),
  created_by  uuid not null,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table public.members (
  id          uuid primary key default gen_random_uuid(),
  family_id   uuid not null references public.families(id),
  user_id     uuid not null unique references neon_auth."user"(id) on delete cascade, -- 1 akun = 1 keluarga
  email       text not null,
  name        text not null,
  role        text not null check (role in ('admin','member')),
  status      text not null default 'active' check (status in ('active','removed')),
  joined_at   timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index on public.members(family_id);

create table public.invites (
  code        text primary key check (code ~ '^[A-Z2-9]{6}$'),
  family_id   uuid not null references public.families(id),
  created_by  uuid not null,
  expires_at  timestamptz not null default now() + interval '7 days',
  used_by     uuid,
  used_at     timestamptz,
  created_at  timestamptz not null default now()
);

create table public.categories (
  id          uuid primary key,
  family_id   uuid not null references public.families(id),
  name        text not null,
  type        text not null check (type in ('in','out')),
  icon        text not null default '',
  is_active   boolean not null default true,
  updated_at  timestamptz not null default now()
);
create index on public.categories(family_id, updated_at);

create table public.goals (
  id                 uuid primary key,
  family_id          uuid not null references public.families(id),
  name               text not null,
  target_amount      numeric(15,2) not null,
  due_date           timestamptz,
  monthly_allocation numeric(15,2) not null default 0,
  status             text not null default 'active',
  is_deleted         boolean not null default false,
  updated_at         timestamptz not null default now()
);
create index on public.goals(family_id, updated_at);

create table public.budgets (
  id               uuid primary key,
  family_id        uuid not null references public.families(id),
  month            text not null check (month ~ '^\d{4}-\d{2}$'),
  category_id      uuid not null,
  type             text not null default 'budget',
  limit_amount     numeric(15,2) not null default 0,
  allocated_amount numeric(15,2) not null default 0,
  updated_at       timestamptz not null default now()
);
create index on public.budgets(family_id, updated_at);

create table public.transactions (
  id             uuid primary key,
  family_id      uuid not null references public.families(id),
  member_user_id uuid not null,
  date           timestamptz not null,
  type           text not null check (type in ('in','out','transfer')),
  amount         numeric(15,2) not null check (amount >= 0),
  category_id    uuid,
  account        text not null default '',
  merchant       text,
  note           text,
  source         text not null check (source in ('notif','ocr','manual')),
  goal_id        uuid,
  receipt_url    text,
  raw_text       text,
  ref_no         text,
  txn_no         text,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  is_deleted     boolean not null default false
);
create index on public.transactions(family_id, updated_at);
create index on public.transactions(family_id, member_user_id);

create table public.audit_log (
  id          uuid primary key default gen_random_uuid(),
  family_id   uuid not null references public.families(id),
  ts          timestamptz not null default now(),
  user_id     uuid not null,
  action      text not null,
  txn_id      uuid,
  before_json jsonb,
  after_json  jsonb
);
create index on public.audit_log(family_id, ts);

-- Global, hanya dibaca app (pola regex notifikasi; diisi admin Nyatet via SQL).
create table public.config_parser (
  id           uuid primary key default gen_random_uuid(),
  package_name text not null,
  bank_group   text not null default '',
  app_name     text not null default '',
  pattern      text,
  field_map    jsonb not null,
  version      int not null default 1,
  is_active    boolean not null default false,
  updated_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------- bantu
create function app.my_family() returns uuid
language sql stable security definer set search_path = public as $$
  select family_id from public.members
  where user_id = auth.uid() and status = 'active'
$$;

create function app.my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from public.members
  where user_id = auth.uid() and status = 'active'
$$;

grant execute on function app.my_family(), app.my_role() to authenticated;

-- updated_at selalu jam server (kursor pull = jam server, bukan jam HP).
create function app.touch() returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end $$;

do $$ declare t text; begin
  foreach t in array array['families','members','categories','goals','budgets','transactions','config_parser'] loop
    execute format('create trigger touch before insert or update on public.%I for each row execute function app.touch()', t);
  end loop;
end $$;

-- Kolom kepemilikan tidak boleh dipindah; anggota tidak boleh soft-delete.
create function app.guard_txn() returns trigger language plpgsql as $$
begin
  if tg_op = 'UPDATE' then
    if new.family_id <> old.family_id or new.member_user_id <> old.member_user_id
       or new.created_at <> old.created_at then
      raise exception 'kolom kepemilikan tidak boleh diubah' using errcode = '42501';
    end if;
    if new.is_deleted <> old.is_deleted and coalesce(app.my_role(), '') <> 'admin'
       and current_user = 'authenticated' then
      raise exception 'hanya admin yang boleh menghapus' using errcode = '42501';
    end if;
  else
    new.created_at := now();
  end if;
  return new;
end $$;
create trigger guard before insert or update on public.transactions
  for each row execute function app.guard_txn();

-- Setiap ubah transaksi tercatat (versi lama → audit_log, last-write-wins).
create function app.audit_txn() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.audit_log(family_id, user_id, action, txn_id, before_json, after_json)
  values (new.family_id, coalesce(auth.uid(), new.member_user_id),
          case when tg_op = 'INSERT' then 'create'
               when new.is_deleted and not old.is_deleted then 'delete'
               else 'update' end,
          new.id,
          case when tg_op = 'UPDATE' then to_jsonb(old) end,
          to_jsonb(new));
  return new;
end $$;
create trigger audit after insert or update on public.transactions
  for each row execute function app.audit_txn();

-- ---------------------------------------------------------------- RLS
alter table public.families      enable row level security;
alter table public.members       enable row level security;
alter table public.invites       enable row level security;
alter table public.categories    enable row level security;
alter table public.goals         enable row level security;
alter table public.budgets       enable row level security;
alter table public.transactions  enable row level security;
alter table public.audit_log     enable row level security;
alter table public.config_parser enable row level security;

grant usage on schema public to authenticated;
grant select on public.families, public.members, public.config_parser, public.audit_log to authenticated;
grant select, insert, update on public.categories, public.goals, public.budgets, public.transactions to authenticated;
grant update (name) on public.families to authenticated;
-- invites: tanpa grant, hanya lewat RPC. Tidak ada grant DELETE di mana pun.

create policy fam_read on public.families for select to authenticated
  using (id = app.my_family());
create policy fam_rename on public.families for update to authenticated
  using (id = app.my_family() and app.my_role() = 'admin');

create policy mem_read on public.members for select to authenticated
  using (family_id = app.my_family());

-- Master data: semua anggota keluarga baca, hanya admin tulis.
do $$ declare t text; begin
  foreach t in array array['categories','goals','budgets'] loop
    execute format('create policy %1$s_read on public.%1$I for select to authenticated using (family_id = app.my_family())', t);
    execute format('create policy %1$s_ins on public.%1$I for insert to authenticated with check (family_id = app.my_family() and app.my_role() = ''admin'')', t);
    execute format('create policy %1$s_upd on public.%1$I for update to authenticated using (family_id = app.my_family() and app.my_role() = ''admin'') with check (family_id = app.my_family())', t);
  end loop;
end $$;

-- Transaksi: admin semua; anggota hanya miliknya, edit ≤7 hari sejak dibuat.
create policy txn_read on public.transactions for select to authenticated
  using (family_id = app.my_family()
         and (app.my_role() = 'admin' or member_user_id = auth.uid()));
create policy txn_ins on public.transactions for insert to authenticated
  with check (family_id = app.my_family()
              and (member_user_id = auth.uid()
                   or (app.my_role() = 'admin' and member_user_id in
                       (select user_id from public.members where family_id = app.my_family()))));
create policy txn_upd on public.transactions for update to authenticated
  using (family_id = app.my_family()
         and (app.my_role() = 'admin'
              or (member_user_id = auth.uid() and created_at > now() - interval '7 days')))
  with check (family_id = app.my_family());

create policy audit_read on public.audit_log for select to authenticated
  using (family_id = app.my_family() and app.my_role() = 'admin');

create policy parser_read on public.config_parser for select to authenticated
  using (is_active);

-- ---------------------------------------------------------------- RPC
-- Dipanggil lewat Data API: POST /rpc/<nama>.
create function public.create_family(p_family_name text, p_display_name text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_fam uuid; v_email text;
begin
  if v_uid is null then raise exception 'belum masuk' using errcode = '28000'; end if;
  if exists (select 1 from members where user_id = v_uid) then
    raise exception 'akun sudah punya keluarga' using errcode = 'P0001';
  end if;
  select email into v_email from neon_auth."user" where id = v_uid;
  insert into families(name, created_by) values (trim(p_family_name), v_uid) returning id into v_fam;
  insert into members(family_id, user_id, email, name, role)
  values (v_fam, v_uid, coalesce(v_email, ''), trim(p_display_name), 'admin');
  return v_fam;
end $$;

create function public.create_invite()
returns text language plpgsql security definer set search_path = public as $$
declare v_code text; v_alpha text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
begin
  if app.my_role() is distinct from 'admin' then
    raise exception 'hanya admin' using errcode = '42501';
  end if;
  loop
    select string_agg(substr(v_alpha, 1 + floor(random() * 32)::int, 1), '')
      into v_code from generate_series(1, 6);
    exit when not exists (select 1 from invites where code = v_code);
  end loop;
  insert into invites(code, family_id, created_by) values (v_code, app.my_family(), auth.uid());
  return v_code;
end $$;

create function public.join_family(p_code text, p_display_name text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_inv invites; v_email text;
begin
  if v_uid is null then raise exception 'belum masuk' using errcode = '28000'; end if;
  if exists (select 1 from members where user_id = v_uid) then
    raise exception 'akun sudah punya keluarga' using errcode = 'P0001';
  end if;
  select * into v_inv from invites where code = upper(trim(p_code)) for update;
  if not found or v_inv.used_at is not null or v_inv.expires_at < now() then
    raise exception 'kode tidak berlaku' using errcode = 'P0002';
  end if;
  select email into v_email from neon_auth."user" where id = v_uid;
  update invites set used_by = v_uid, used_at = now() where code = v_inv.code;
  insert into members(family_id, user_id, email, name, role)
  values (v_inv.family_id, v_uid, coalesce(v_email, ''), trim(p_display_name), 'member');
  return v_inv.family_id;
end $$;

-- Keluar keluarga. Admin terakhir tidak boleh keluar selama masih ada anggota.
create function public.leave_family()
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_fam uuid := app.my_family();
begin
  if v_fam is null then return; end if;
  if app.my_role() = 'admin'
     and not exists (select 1 from members where family_id = v_fam and role = 'admin'
                     and user_id <> v_uid and status = 'active')
     and exists (select 1 from members where family_id = v_fam and user_id <> v_uid
                 and status = 'active') then
    raise exception 'tunjuk admin lain dulu' using errcode = 'P0003';
  end if;
  delete from members where user_id = v_uid;
end $$;

revoke execute on function public.create_family(text, text), public.create_invite(),
  public.join_family(text, text), public.leave_family() from public;
grant execute on function public.create_family(text, text), public.create_invite(),
  public.join_family(text, text), public.leave_family() to authenticated;

commit;
