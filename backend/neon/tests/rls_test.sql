-- Uji aturan peran (RLS + RPC). Satu blok DO; selalu diakhiri RAISE supaya
-- semua data uji di-rollback. Hasil yang diharapkan: error 'SEMUA LULUS (n)'.
do $test$
declare
  a uuid := '00000000-0000-0000-0000-00000000000a'; -- admin keluarga 1
  m uuid := '00000000-0000-0000-0000-00000000000b'; -- anggota keluarga 1
  x uuid := '00000000-0000-0000-0000-00000000000c'; -- admin keluarga 2
  fam1 uuid; fam2 uuid; code text; n int; ok int := 0;
  t_a uuid := gen_random_uuid(); t_m uuid := gen_random_uuid(); t_old uuid := gen_random_uuid();
begin
  insert into neon_auth."user"(id, name, email, "emailVerified", "createdAt", "updatedAt")
  values (a, 'Bapak', 'a@uji.test', true, now(), now()),
         (m, 'Anak',  'm@uji.test', true, now(), now()),
         (x, 'Lain',  'x@uji.test', true, now(), now());

  -- helper: jadi user tertentu dengan role authenticated
  perform set_config('role', 'authenticated', true);

  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  fam1 := public.create_family('Keluarga Uji', 'Bapak');
  code := public.create_invite();
  assert code ~ '^[A-Z2-9]{6}$', 'format kode'; ok := ok + 1;

  begin perform public.create_family('Dua', 'Bapak'); assert false, '1 akun 1 keluarga';
  exception when sqlstate 'P0001' then ok := ok + 1; end;

  perform set_config('request.jwt.claims', json_build_object('sub', m, 'role', 'authenticated')::text, true);
  begin perform public.join_family('ZZZZZZ', 'Anak'); assert false, 'kode salah ditolak';
  exception when sqlstate 'P0002' then ok := ok + 1; end;
  assert public.join_family(lower(code), 'Anak') = fam1, 'gabung pakai kode'; ok := ok + 1;

  begin perform public.create_invite(); assert false, 'anggota tak boleh buat kode';
  exception when sqlstate '42501' then ok := ok + 1; end;

  -- kode sekali pakai
  perform set_config('request.jwt.claims', json_build_object('sub', x, 'role', 'authenticated')::text, true);
  begin perform public.join_family(code, 'Lain'); assert false, 'kode sekali pakai';
  exception when sqlstate 'P0002' then ok := ok + 1; end;
  fam2 := public.create_family('Keluarga Lain', 'Lain');

  -- anggota catat transaksi milik sendiri
  perform set_config('request.jwt.claims', json_build_object('sub', m, 'role', 'authenticated')::text, true);
  insert into transactions(id, family_id, member_user_id, date, type, amount, source)
  values (t_m, fam1, m, now(), 'out', 15000, 'manual');
  ok := ok + 1;
  begin
    insert into transactions(id, family_id, member_user_id, date, type, amount, source)
    values (gen_random_uuid(), fam1, a, now(), 'out', 1, 'manual');
    assert false, 'anggota tak boleh catat atas nama orang lain';
  exception when insufficient_privilege then ok := ok + 1; end;
  begin
    insert into categories(id, family_id, name, type) values (gen_random_uuid(), fam1, 'X', 'out');
    assert false, 'anggota tak boleh tambah kategori';
  exception when insufficient_privilege then ok := ok + 1; end;

  -- admin catat dua transaksi
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  insert into transactions(id, family_id, member_user_id, date, type, amount, source)
  values (t_a, fam1, a, now(), 'in', 5000000, 'manual');
  insert into categories(id, family_id, name, type) values (gen_random_uuid(), fam1, 'Makan', 'out');
  select count(*) into n from transactions; assert n = 2, 'admin lihat semua transaksi keluarga'; ok := ok + 1;

  -- anggota hanya lihat miliknya
  perform set_config('request.jwt.claims', json_build_object('sub', m, 'role', 'authenticated')::text, true);
  select count(*) into n from transactions; assert n = 1, 'anggota hanya lihat miliknya'; ok := ok + 1;
  select count(*) into n from categories; assert n = 1, 'anggota lihat kategori keluarga'; ok := ok + 1;
  update transactions set amount = 20000 where id = t_m; get diagnostics n = row_count;
  assert n = 1, 'anggota edit miliknya'; ok := ok + 1;
  update transactions set amount = 1 where id = t_a; get diagnostics n = row_count;
  assert n = 0, 'anggota tak bisa edit milik admin'; ok := ok + 1;
  begin update transactions set is_deleted = true where id = t_m; assert false, 'anggota tak boleh hapus';
  exception when insufficient_privilege then ok := ok + 1; end;
  begin delete from transactions where id = t_m; assert false, 'tak ada delete fisik';
  exception when insufficient_privilege then ok := ok + 1; end;
  select count(*) into n from audit_log; assert n = 0, 'anggota tak lihat audit'; ok := ok + 1;

  -- batas edit 7 hari (dibuat lama → anggota tak bisa edit)
  reset role;
  alter table transactions disable trigger guard;
  update transactions set created_at = now() - interval '8 days' where id = t_m;
  alter table transactions enable trigger guard;
  perform set_config('role', 'authenticated', true);
  update transactions set amount = 30000 where id = t_m; get diagnostics n = row_count;
  assert n = 0, 'anggota tak bisa edit > 7 hari'; ok := ok + 1;

  -- admin soft delete + audit
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  update transactions set is_deleted = true where id = t_m; get diagnostics n = row_count;
  assert n = 1, 'admin soft delete'; ok := ok + 1;
  select count(*) into n from audit_log where txn_id = t_m and action = 'delete';
  assert n = 1, 'hapus tercatat di audit'; ok := ok + 1;
  begin update transactions set family_id = fam2 where id = t_a; assert false, 'tak bisa pindah keluarga';
  exception when insufficient_privilege then ok := ok + 1; end;

  -- keluarga lain tak melihat apa pun
  perform set_config('request.jwt.claims', json_build_object('sub', x, 'role', 'authenticated')::text, true);
  select count(*) into n from transactions; assert n = 0, 'isolasi keluarga: transaksi'; ok := ok + 1;
  select count(*) into n from members; assert n = 1, 'isolasi keluarga: anggota'; ok := ok + 1;
  select count(*) into n from invites; assert false, 'invites tak bisa dibaca langsung';
exception
  when insufficient_privilege then
    if ok = 23 then raise exception 'SEMUA LULUS (24)';
    else raise exception 'GAGAL: izin ditolak tak terduga setelah % cek: %', ok, sqlerrm; end if;
end
$test$;
