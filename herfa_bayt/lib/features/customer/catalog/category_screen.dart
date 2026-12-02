import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/herfa_motifs.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../shared/widgets/header_actions.dart';
import 'product_list_view.dart';

/// منتجات تصنيف واحد مع ترويسة بلون التصنيف وخيارات ترتيب.
/// مرتبط بـ: التصنيفات في الرئيسية وتبويب التصنيفات وإعلانات نوع "تصنيف".
class CategoryScreen extends StatefulWidget {
  const CategoryScreen({super.key, required this.categoryId, this.category});
  final int categoryId;
  final ProductCategory? category;

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  late ProductFilter _filter = ProductFilter(categoryId: widget.categoryId);

  @override
  Widget build(BuildContext context) {
    final c = widget.category;
    final color = c?.color ?? context.colors.primary;
    return Scaffold(
      appBar: AppBar(title: Text(c?.name ?? 'التصنيف'), actions: const [CartButton()]),
      body: PagedProductList(
        filter: _filter,
        header: Column(children: [
          SaduBand(height: 12, color: color, opacity: .7),
          SizedBox(
            height: 52,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              scrollDirection: Axis.horizontal,
              children: [
                for (final s in ProductSort.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(s.label),
                      selected: _filter.sort == s,
                      onSelected: (_) => setState(() => _filter = _filter.copyWith(sort: s)),
                    ),
                  ),
              ],
            ),
          ),
        ]),
        emptyTitle: 'لا توجد منتجات في هذا التصنيف بعد',
      ),
    );
  }
}
