-- Uji dompet Pribadi (0004). Selalu diakhiri RAISE 'SEMUA LULUS (n)' → rollback.
do $test$
declare
  a uuid := '00000000-0000-0000-0000-00000000000a'; -- admin
  m uuid := '00000000-0000-0000-0000-00000000000b'; -- anggota
  fam uuid; code text; n int; ok int := 0;
  tp uuid := gen_random_uuid(); tf uuid := gen_random_uuid(); ta uuid := gen_random_uuid();
begin
  insert into neon_auth."user"(id, name, email, "emailVerified", "createdAt", "updatedAt")
  values (a, 'Bapak', 'a@uji.test', true, now(), now()), (m, 'Anak', 'm@uji.test', true, now(), now());
  perform set_config('role', 'authenticated', true);

  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  fam := public.create_family('Uji', 'Bapak'); code := public.create_invite();
  insert into family_settings(family_id, key, value) values (fam, 'show_pockets_to_members', 'true');
  -- admin: satu transaksi pribadi sendiri
  insert into transactions(id, family_id, member_user_id, date, type, amount, source, is_private)
  values (ta, fam, a, now(), 'out', 5000, 'manual', true);

  perform set_config('request.jwt.claims', json_build_object('sub', m, 'role', 'authenticated')::text, true);
  perform public.join_family(code, 'Anak');
  -- anggota: transaksi pribadi + keluarga, gelas & tuang pribadi, setelan pribadi
  insert into transactions(id, family_id, member_user_id, date, type, amount, source, is_private)
  values (tp, fam, m, now(), 'out', 20000, 'manual', true),
         (tf, fam, m, now(), 'out', 30000, 'manual', false);
  insert into budgets(id, family_id, month, category_id, is_private, allocated_amount)
  values (gen_random_uuid(), fam, '2026-12', gen_random_uuid(), true, 100000);
  insert into pocket_moves(id, family_id, member_email, date, amount, from_pocket, to_pocket, is_private)
  values ('p1', fam, 'm@uji.test', now(), 50000, 'unallocated', 'cat:x', true);
  insert into private_settings(family_id, key, value) values (fam, 'opening_balance', '250000');
  ok := ok + 1;
  select count(*) into n from transactions; assert n = 2, 'anggota lihat miliknya saja'; ok := ok + 1;
  update transactions set is_deleted = true where id = tp; get diagnostics n = row_count;
  assert n = 1, 'pemilik boleh hapus transaksi pribadi'; ok := ok + 1;
  begin
    update transactions set is_private = true where id = tf; assert false, 'status pribadi terkunci';
  exception when insufficient_privilege then ok := ok + 1; end;
  begin
    insert into pocket_moves(id, family_id, member_email, date, amount, from_pocket, to_pocket, is_private)
    values ('k1', fam, 'm@uji.test', now(), 1, 'a', 'b', false); assert false, 'anggota tak boleh tuang keluarga';
  exception when insufficient_privilege then ok := ok + 1; end;

  -- admin tidak boleh melihat / mengubah apa pun yang pribadi milik anggota
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  select count(*) into n from transactions where member_user_id = m;
  assert n = 1, 'admin hanya lihat transaksi keluarga anggota'; ok := ok + 1;
  select count(*) into n from transactions where family_id = fam; assert n = 2, 'admin lihat pribadinya sendiri'; ok := ok + 1;
  select count(*) into n from budgets where is_private; assert n = 0, 'gelas pribadi tersembunyi'; ok := ok + 1;
  select count(*) into n from pocket_moves where is_private; assert n = 0, 'tuang pribadi tersembunyi'; ok := ok + 1;
  select count(*) into n from private_settings; assert n = 0, 'setelan pribadi tersembunyi'; ok := ok + 1;
  select count(*) into n from audit_log where txn_id = tp; assert n = 0, 'jejak pribadi tersembunyi'; ok := ok + 1;
  select count(*) into n from audit_log where txn_id = tf; assert n >= 1, 'jejak keluarga tetap terlihat'; ok := ok + 1;
  update transactions set amount = 1 where id = tp; get diagnostics n = row_count;
  assert n = 0, 'admin tak bisa ubah pribadi anggota'; ok := ok + 1;
  begin
    insert into transactions(id, family_id, member_user_id, date, type, amount, source, is_private)
    values (gen_random_uuid(), fam, m, now(), 'out', 1, 'manual', true);
    assert false, 'admin tak boleh menulis atas nama pribadi anggota';
  exception when insufficient_privilege then ok := ok + 1; end;

  -- anggota lihat setelan & tuang pribadinya
  perform set_config('request.jwt.claims', json_build_object('sub', m, 'role', 'authenticated')::text, true);
  select count(*) into n from private_settings; assert n = 1, 'setelan pribadi milik sendiri'; ok := ok + 1;
  select count(*) into n from pocket_moves where is_private; assert n = 1, 'tuang pribadi milik sendiri'; ok := ok + 1;
  raise exception 'SEMUA LULUS (%)', ok;
end
$test$;
