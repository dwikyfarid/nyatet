-- Wishlist ritme (Des 2026): impian bisa ditimba harian, mingguan, atau bulanan.
-- rhythm_amount = nominal per ritme yang diketik pengguna.
-- monthly_allocation tetap padanan per bulan (dipakai kantong/alokasi).
-- Additif: baris lama otomatis 'monthly' dengan rhythm_amount 0
-- (app memakai monthly_allocation bila rhythm_amount 0).

alter table public.goals
  add column rhythm        text not null default 'monthly'
    check (rhythm in ('daily','weekly','monthly')),
  add column rhythm_amount numeric(15,2) not null default 0
    check (rhythm_amount >= 0);
