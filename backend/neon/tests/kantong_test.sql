-- Uji aturan kantong (0002). Selalu diakhiri RAISE 'SEMUA LULUS (n)' → rollback.
do $test$
declare
  a uuid := '00000000-0000-0000-0000-00000000000a';
  m uuid := '00000000-0000-0000-0000-00000000000b';
  fam uuid; code text; n int; ok int := 0;
begin
  insert into neon_auth."user"(id, name, email, "emailVerified", "createdAt", "updatedAt")
  values (a, 'Bapak', 'a@uji.test', true, now(), now()), (m, 'Anak', 'm@uji.test', true, now(), now());
  perform set_config('role', 'authenticated', true);

  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  fam := public.create_family('Uji', 'Bapak'); code := public.create_invite();
  insert into pocket_moves(id, family_id, member_email, date, amount, from_pocket, to_pocket)
  values ('cutover:g1', fam, 'a@uji.test', now(), 100000, 'bebas', 'tujuan:g1');
  insert into family_settings(family_id, key, value) values (fam, 'opening_balance', '500000'),
    (fam, 'show_pockets_to_members', 'false');
  ok := ok + 1;
  begin
    insert into pocket_moves(id, family_id, date, amount, from_pocket, to_pocket)
    values ('x', fam, now(), 0, 'a', 'b'); assert false, 'nominal harus > 0';
  exception when check_violation then ok := ok + 1; end;

  perform set_config('request.jwt.claims', json_build_object('sub', m, 'role', 'authenticated')::text, true);
  perform public.join_family(code, 'Anak');
  select count(*) into n from pocket_moves; assert n = 0, 'kantong tersembunyi bagi anggota'; ok := ok + 1;
  select count(*) into n from family_settings; assert n = 1, 'anggota hanya lihat flag'; ok := ok + 1;
  begin
    insert into pocket_moves(id, family_id, date, amount, from_pocket, to_pocket)
    values ('y', fam, now(), 1, 'a', 'b'); assert false, 'anggota tak boleh pindah uang';
  exception when insufficient_privilege then ok := ok + 1; end;
  begin
    insert into family_settings(family_id, key, value) values (fam, 'income_estimate', '1');
    assert false, 'anggota tak boleh ubah setelan';
  exception when insufficient_privilege then ok := ok + 1; end;

  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  update family_settings set value = 'true' where key = 'show_pockets_to_members';
  perform set_config('request.jwt.claims', json_build_object('sub', m, 'role', 'authenticated')::text, true);
  select count(*) into n from pocket_moves; assert n = 1, 'flag true → anggota lihat kantong'; ok := ok + 1;
  update pocket_moves set amount = 1; get diagnostics n = row_count;
  assert n = 0, 'anggota tetap tak bisa ubah'; ok := ok + 1;
  raise exception 'SEMUA LULUS (%)', ok;
end
$test$;
