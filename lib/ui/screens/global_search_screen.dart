// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../widgets/global_search_results.dart';

/// L20 — cari global (F17): satu layar push dari ikon ⌕ Beranda atau
/// `Cari di semua` di Transaksi. Kembali = layar asal dengan state utuh.
class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(globalQueryProvider));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(globalQueryProvider);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) ref.read(globalQueryProvider.notifier).state = '';
      },
      child: Scaffold(
        appBar: AppBar(
          title: Semantics(
            label: 'Cari di semua data',
            textField: true,
            child: TextField(
              key: const Key('global-search'),
              controller: _controller,
              autofocus: query.isEmpty,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Cari transaksi, kategori, tujuan, anggota…',
                border: InputBorder.none,
              ),
              onChanged: (v) =>
                  ref.read(globalQueryProvider.notifier).state = v,
            ),
          ),
          actions: [
            if (query.isNotEmpty)
              IconButton(
                tooltip: 'Hapus kata cari',
                onPressed: () {
                  _controller.clear();
                  ref.read(globalQueryProvider.notifier).state = '';
                },
                icon: const Icon(Icons.close),
              ),
          ],
        ),
        body: query.trim().isEmpty
            ? const SizedBox.shrink()
            : ref.watch(globalSearchProvider).when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('Pencarian gagal: $e')),
                  data: (result) => GlobalSearchResults(result: result),
                ),
      ),
    );
  }
}
