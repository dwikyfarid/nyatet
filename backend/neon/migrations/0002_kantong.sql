-- Kantong (PR #31): pocket_moves, family_settings, alasan hapus transaksi.
-- Hanya admin memindah uang antar-kantong. Anggota baca saldo kantong hanya
-- bila family_settings.show_pockets_to_members = 'true'.

begin;

alter table public.transactions
  add column delete_reason text,
  add column delete_note   text;

create table public.pocket_moves (
  id             text not null,          -- uuid, atau deterministik "cutover:<goalId>"
  family_id      uuid not null references public.families(id),
  member_user_id uuid not null default auth.uid(),
  member_email   text not null default '',
  date           timestamptz not null,
  amount         numeric(15,2) not null check (amount > 0),
  from_pocket    text not null,
  to_pocket      text not null check (to_pocket <> from_pocket),
  note           text,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  is_deleted     boolean not null default false,
  primary key (family_id, id)
);
create index on public.pocket_moves(family_id, updated_at);

create table public.family_settings (
  family_id  uuid not null references public.families(id),
  key        text not null check (key in
               ('income_estimate','opening_balance','pocket_cutover','show_pockets_to_members')),
  value      text not null,
  updated_at timestamptz not null default now(),
  primary key (family_id, key)
);

create trigger touch before insert or update on public.pocket_moves
  for each row execute function app.touch();
create trigger touch before insert or update on public.family_settings
  for each row execute function app.touch();

create function app.pockets_visible() returns boolean
language sql stable security definer set search_path = public as $$
  select app.my_role() = 'admin'
      or coalesce((select value = 'true' from public.family_settings
                   where family_id = app.my_family() and key = 'show_pockets_to_members'), false)
$$;
grant execute on function app.pockets_visible() to authenticated;

alter table public.pocket_moves    enable row level security;
alter table public.family_settings enable row level security;
grant select, insert, update on public.pocket_moves, public.family_settings to authenticated;

create policy pm_read on public.pocket_moves for select to authenticated
  using (family_id = app.my_family() and app.pockets_visible());
create policy pm_ins on public.pocket_moves for insert to authenticated
  with check (family_id = app.my_family() and app.my_role() = 'admin');
create policy pm_upd on public.pocket_moves for update to authenticated
  using (family_id = app.my_family() and app.my_role() = 'admin')
  with check (family_id = app.my_family());

-- Anggota selalu boleh baca flag tampil-kantong; kunci lain hanya bila kantong terlihat.
create policy fs_read on public.family_settings for select to authenticated
  using (family_id = app.my_family()
         and (key = 'show_pockets_to_members' or app.pockets_visible()));
create policy fs_ins on public.family_settings for insert to authenticated
  with check (family_id = app.my_family() and app.my_role() = 'admin');
create policy fs_upd on public.family_settings for update to authenticated
  using (family_id = app.my_family() and app.my_role() = 'admin')
  with check (family_id = app.my_family());

commit;
