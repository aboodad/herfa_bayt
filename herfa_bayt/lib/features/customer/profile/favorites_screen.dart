import 'package:flutter/material.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/product_card.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/repositories/repos.dart';

/// المنتجات المحفوظة في المفضلة (جدول favorites).
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late Future<List<Product>> _future = Repos.customer.favoriteProducts();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('المفضلة')),
        body: RefreshIndicator(
          onRefresh: () async => setState(() => _future = Repos.customer.favoriteProducts()),
          child: AsyncView<List<Product>>(
            future: _future,
            isEmpty: (l) => l.isEmpty,
            empty: const EmptyState(icon: Icons.favorite_border_rounded, title: 'لا توجد منتجات مفضلة', message: 'اضغط على القلب في أي منتج لحفظه هنا'),
            builder: (list) => ProductGrid(products: list, shrinkWrap: false),
          ),
        ),
      );
}
