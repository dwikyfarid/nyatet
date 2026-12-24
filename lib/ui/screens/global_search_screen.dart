// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../v2/tetes_style.dart';
import '../widgets/global_search_results.dart';
import '../widgets/tetes.dart';
import '../widgets/tetes_controls.dart';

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
      child: TetesPage(
        body: Builder(
          builder: (context) => Column(
            children: [
              ColoredBox(
                color: SkyColors.of(context).sky,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(4, 6, 16, 10),
                  child: Row(
                    children: [
                      const BackButton(color: Colors.white),
                      Expanded(child: _field(query)),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: query.trim().isEmpty
                    ? const TetesMessage(title: 'Mau cari apa?')
                    : ref.watch(globalSearchProvider).when(
                          skipLoadingOnReload: true,
                          loading: () => const SizedBox.shrink(),
                          error: (_, __) => TetesMessage(
                            title: 'Pencarian gagal',
                            mood: TetesMood.cemas,
                            actions: [
                              FilledButton(
                                onPressed: () =>
                                    ref.invalidate(globalSearchProvider),
                                child: const Text('Coba lagi'),
                              ),
                            ],
                          ),
                          data: (result) => GlobalSearchResults(
                            result: result,
                            onClear: _clear,
                          ),
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _clear() {
    _controller.clear();
    ref.read(globalQueryProvider.notifier).state = '';
  }

  Widget _field(String query) => Semantics(
        label: 'Cari di semua data',
        textField: true,
        child: TextField(
          key: const Key('global-search'),
          controller: _controller,
          autofocus: query.isEmpty,
          textInputAction: TextInputAction.search,
          style: TetesStyle.body(16, heavy: true),
          decoration: tetesInput('Transaksi, gelas, wishlist').copyWith(
            fillColor: Colors.white,
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Hapus kata cari',
                    onPressed: _clear,
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
          onChanged: (v) => ref.read(globalQueryProvider.notifier).state = v,
        ),
      );
}
