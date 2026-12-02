import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';
import 'product_list_view.dart';

/// البحث مع الفلاتر: السعر، التصنيف، المدينة، التقييم، "متاح الآن"، والترتيب.
/// الكتابة تنتظر 400 ملي ثانية بعد آخر حرف قبل البحث (Debounce) لتقليل الطلبات.
/// مرتبط بـ: CatalogRepository.products(ProductFilter)، PagedProductList.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialQuery});
  final String? initialQuery;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _query = TextEditingController(text: widget.initialQuery);
  late ProductFilter _filter = ProductFilter(query: widget.initialQuery);
  Timer? _debounce;

  void _onQuery(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => setState(() => _filter = _filter.copyWith(query: v)));
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<ProductFilter>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FilterSheet(initial: _filter),
    );
    if (result != null) setState(() => _filter = result);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: TextField(
            controller: _query,
            autofocus: widget.initialQuery == null,
            onChanged: _onQuery,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(hintText: 'ابحث عن منتج…', prefixIcon: Icon(Icons.search_rounded), isDense: true),
          ),
          actions: [
            IconButton(
              onPressed: _openFilters,
              icon: Badge(isLabelVisible: _filter.activeCount > 0, label: Text('${_filter.activeCount}'), child: const Icon(Icons.tune_rounded)),
            ),
          ],
        ),
        body: PagedProductList(
          filter: _filter,
          header: Padding(
            padding: Insets.screen.copyWith(top: 8),
            child: Row(children: [
              Text('الترتيب:', style: context.text.bodySmall),
              const SizedBox(width: 8),
              DropdownButton<ProductSort>(
                value: _filter.sort,
                underline: const SizedBox(),
                items: [for (final s in ProductSort.values) DropdownMenuItem(value: s, child: Text(s.label))],
                onChanged: (s) => setState(() => _filter = _filter.copyWith(sort: s)),
              ),
            ]),
          ),
        ),
      );
}

/// نافذة الفلاتر السفلية
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});
  final ProductFilter initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late ProductFilter f = widget.initial;
  late RangeValues _price = RangeValues(f.minPrice ?? 0, f.maxPrice ?? 30000);
  List<ProductCategory> _cats = [];

  @override
  void initState() {
    super.initState();
    Repos.catalog.categories().then((c) => mounted ? setState(() => _cats = c) : null);
  }

  @override
  Widget build(BuildContext context) {
    final cities = Provider.of<SessionController>(context, listen: false).cities;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('تصفية النتائج', style: context.text.titleLarge),
          const SizedBox(height: 18),
          Text('السعر', style: context.text.titleSmall),
          RangeSlider(
            values: _price,
            min: 0,
            max: 30000,
            divisions: 30,
            labels: RangeLabels(_price.start.round().toString(), _price.end.round().toString()),
            onChanged: (v) => setState(() => _price = v),
          ),
          Text('التصنيف', style: context.text.titleSmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in _cats)
              ChoiceChip(
                label: Text(c.name),
                selected: f.categoryId == c.id,
                onSelected: (s) => setState(() => f = f.copyWith(categoryId: () => s ? c.id : null)),
              ),
          ]),
          const SizedBox(height: 16),
          Text('المدينة', style: context.text.titleSmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in cities)
              ChoiceChip(
                label: Text(c.name),
                selected: f.cityId == c.id,
                onSelected: (s) => setState(() => f = f.copyWith(cityId: () => s ? c.id : null)),
              ),
          ]),
          const SizedBox(height: 16),
          Text('التقييم', style: context.text.titleSmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final r in [3.0, 4.0, 4.5])
              ChoiceChip(
                label: Text('$r+ ★'),
                selected: f.minRating == r,
                onSelected: (s) => setState(() => f = f.copyWith(minRating: () => s ? r : null)),
              ),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('متاح الآن فقط'),
            subtitle: const Text('المتاجر المفتوحة والمنتجات المتوفرة'),
            value: f.onlyOpen,
            onChanged: (v) => setState(() => f = f.copyWith(onlyOpen: v)),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, ProductFilter(query: f.query, sort: f.sort)),
                child: const Text('مسح الكل'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.pop(
                  context,
                  f.copyWith(
                    minPrice: () => _price.start > 0 ? _price.start : null,
                    maxPrice: () => _price.end < 30000 ? _price.end : null,
                  ),
                ),
                child: const Text('عرض النتائج'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
