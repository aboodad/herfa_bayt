import 'package:flutter/material.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/product_card.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/repositories/repos.dart';
import '../../shared/widgets/header_actions.dart';

/// صفحة كل العروض السارية (تُفتح من "عرض الكل" ومن تبويب العروض) مع فلتر حسب التصنيف.
/// مرتبط بـ: CatalogRepository.offerProducts (منتجات لها عرض ساري في جدول offers).
class OffersScreen extends StatefulWidget {
  const OffersScreen({super.key, this.asTab = false});
  final bool asTab;

  @override
  State<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends State<OffersScreen> {
  late Future<List<Product>> _future = Repos.catalog.offerProducts(limit: 60);
  int? _category;

  void _reload() => setState(() => _future = Repos.catalog.offerProducts(limit: 60));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.asTab,
          title: const Text('العروض'),
          actions: const [CartButton()],
        ),
        body: RefreshIndicator(
          onRefresh: () async => _reload(),
          child: AsyncView<List<Product>>(
            future: _future,
            onRetry: _reload,
            isEmpty: (l) => l.isEmpty,
            empty: const EmptyState(icon: Icons.local_offer_outlined, title: 'لا توجد عروض الآن', message: 'تابع الأسر لتصلك عروضها الجديدة'),
            builder: (all) {
              final cats = {for (final p in all) p.categoryId: p.categoryName ?? ''};
              final list = _category == null ? all : all.where((p) => p.categoryId == _category).toList();
              return ListView(children: [
                SizedBox(
                  height: 52,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(label: const Text('الكل'), selected: _category == null, onSelected: (_) => setState(() => _category = null)),
                      ),
                      for (final e in cats.entries)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(label: Text(e.value), selected: _category == e.key, onSelected: (_) => setState(() => _category = e.key)),
                        ),
                    ],
                  ),
                ),
                ProductGrid(products: list),
              ]);
            },
          ),
        ),
      );
}
