import 'package:flutter/material.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/product_card.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../../data/repositories/repos.dart';

/// قائمة منتجات بتحميل تدريجي (Pagination): تُحمّل 20 منتجًا ثم 20 أخرى عند الوصول للأسفل.
/// تُستخدم في البحث وصفحة التصنيف ومتجر الأسرة. تتغير النتائج عند تغيّر الفلتر.
class PagedProductList extends StatefulWidget {
  const PagedProductList({super.key, required this.filter, this.header, this.emptyTitle = 'لا توجد نتائج'});
  final ProductFilter filter;
  final Widget? header;
  final String emptyTitle;

  @override
  State<PagedProductList> createState() => _PagedProductListState();
}

class _PagedProductListState extends State<PagedProductList> {
  final _items = <Product>[];
  final _scroll = ScrollController();
  int _page = 0;
  bool _loading = false;
  bool _done = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _loadMore();
    });
    // التحميل الأول بعد اكتمال initState (لا يجوز استدعاء setState داخل initState مباشرة)
    Future.microtask(_loadMore);
  }

  @override
  void didUpdateWidget(covariant PagedProductList old) {
    super.didUpdateWidget(old);
    if (old.filter != widget.filter) Future.microtask(_reset);
  }

  void _reset() {
    setState(() {
      _items.clear();
      _page = 0;
      _done = false;
      _error = null;
    });
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || _done) return;
    setState(() => _loading = true);
    try {
      final next = await Repos.catalog.products(widget.filter, page: _page);
      if (!mounted) return;
      setState(() {
        _items.addAll(next);
        _page++;
        _done = next.length < 20;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && _items.isEmpty) {
      return EmptyState(icon: Icons.wifi_off_rounded, title: 'تعذر التحميل', actionLabel: 'إعادة المحاولة', onAction: _reset);
    }
    return RefreshIndicator(
      onRefresh: () async => _reset(),
      child: ListView(controller: _scroll, children: [
        if (widget.header != null) widget.header!,
        if (_items.isEmpty && _loading) const SkeletonGrid(),
        if (_items.isEmpty && !_loading) SizedBox(height: 360, child: EmptyState(icon: Icons.search_off_rounded, title: widget.emptyTitle)),
        if (_items.isNotEmpty) ProductGrid(products: _items),
        if (_items.isNotEmpty && _loading) const Padding(padding: EdgeInsets.all(16), child: AppLoader()),
      ]),
    );
  }
}
