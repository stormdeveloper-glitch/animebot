import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets.dart';

const catalogFilters = {
  'all': 'Barchasi',
  'ongoing': 'OnGoing',
  'done': 'Tugallangan',
  'top': 'Top',
  'new': 'Yangi',
  'age0': '0+',
  'age7': '7+',
  'age13': '13+',
  'age16': '16+',
  'age18': '18+',
};

const _ageOrder = ['0+', '7+', '13+', '16+', '18+'];

/// Saytdagi filtr mantiqi: yosh filtri shu yoshgacha bo'lganlarni ko'rsatadi, 18+ faqat 18+.
List<Anime> applyFilter(List<Anime> all, String f) {
  switch (f) {
    case 'ongoing':
      return all.where((a) => a.ongoing).toList();
    case 'done':
      return all.where((a) => !a.ongoing).toList();
    case 'top':
      return [...all]..sort((a, b) => b.qidiruv.compareTo(a.qidiruv));
    case 'new':
      return [...all]..sort((a, b) => b.id.compareTo(a.id));
  }
  if (f.startsWith('age')) {
    final max = '${f.substring(3)}+';
    if (max == '18+') return all.where((a) => a.yoshToifa == '18+').toList();
    final allowed = _ageOrder.sublist(0, _ageOrder.indexOf(max) + 1);
    return all.where((a) => allowed.contains(a.yoshToifa)).toList();
  }
  return all;
}

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});
  @override
  State<CatalogScreen> createState() => CatalogScreenState();
}

class CatalogScreenState extends State<CatalogScreen> {
  late Future<List<Anime>> _future = Api.animes();
  String _query = '', _filter = 'all';
  Timer? _debounce;

  /// Bosh sahifadan "Barchasi" bosilganda.
  void setFilter(String f) => setState(() => _filter = f);

  void _onQuery(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      setState(() {
        _query = q.trim();
        _future = Api.animes(q: _query);
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: _onQuery,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(hintText: 'Anime nomi yoki janr...', prefixIcon: Icon(Icons.search_rounded)),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final e in catalogFilters.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(e.value),
                      selected: _filter == e.key,
                      showCheckmark: false,
                      labelStyle: TextStyle(fontWeight: FontWeight.w700, color: _filter == e.key ? Colors.white : muted),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      onSelected: (_) => setState(() => _filter = e.key),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Anime>>(
              future: _future,
              builder: (context, snap) {
                if (snap.hasError) {
                  return ErrorRetry("Yuklab bo'lmadi", onRetry: () => setState(() => _future = Api.animes(q: _query)));
                }
                final list = snap.hasData ? applyFilter(snap.data!, _filter) : null;
                return CustomScrollView(slivers: [
                  if (list != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: Text('${list.length} ta anime', style: const TextStyle(color: muted)),
                      ),
                    ),
                  if (list != null && list.isEmpty)
                    const SliverToBoxAdapter(child: EmptyState(Icons.search_off_rounded, 'Hech narsa topilmadi')),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    sliver: list == null
                        ? posterGridSkeleton()
                        : SliverGrid.builder(
                            key: ValueKey('$_query|$_filter'), // filtr almashsa animatsiya qaytadan
                            gridDelegate: posterGridDelegate,
                            itemCount: list.length,
                            itemBuilder: (_, i) => FadeSlideIn(index: i, child: PosterCard(list[i])),
                          ),
                  ),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}
