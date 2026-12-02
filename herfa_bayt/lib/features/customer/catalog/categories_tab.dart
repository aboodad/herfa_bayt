import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/herfa_motifs.dart';
import '../../../core/widgets/tilt_card.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/repositories/repos.dart';
import '../../shared/widgets/header_actions.dart';

/// تبويب التصنيفات: كل التصنيفات النشطة كبطاقات كبيرة بلون كل تصنيف.
/// أي تصنيف يضيفه الأدمن أو يخفيه يظهر/يختفي هنا فورًا (جدول categories).
class CategoriesTab extends StatefulWidget {
  const CategoriesTab({super.key});

  @override
  State<CategoriesTab> createState() => _CategoriesTabState();
}

class _CategoriesTabState extends State<CategoriesTab> {
  late Future<List<ProductCategory>> _future = Repos.catalog.categories();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('التصنيفات'),
          actions: [IconButton(onPressed: () => context.push('/search'), icon: const Icon(Icons.search_rounded)), const CartButton()],
        ),
        body: RefreshIndicator(
          onRefresh: () async => setState(() => _future = Repos.catalog.categories()),
          child: AsyncView<List<ProductCategory>>(
            future: _future,
            onRetry: () => setState(() => _future = Repos.catalog.categories()),
            isEmpty: (l) => l.isEmpty,
            builder: (cats) => GridView.builder(
              padding: Insets.screen.copyWith(top: 8, bottom: 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 14, crossAxisSpacing: 14, childAspectRatio: 1.05),
              itemCount: cats.length,
              itemBuilder: (_, i) => _CategoryTile(category: cats[i])
                  .animate(delay: (60 * i).ms)
                  .fadeIn(duration: 400.ms)
                  .slideY(begin: .1, curve: Curves.easeOutCubic),
            ),
          ),
        ),
      );
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category});
  final ProductCategory category;

  @override
  Widget build(BuildContext context) => TiltCard(
        borderRadius: Radii.card,
        child: GestureDetector(
          onTap: () => context.push('/category/${category.id}', extra: category),
          child: Container(
            decoration: BoxDecoration(
              color: category.color.withValues(alpha: context.isDark ? .22 : .12),
              borderRadius: Radii.card,
              border: Border.all(color: category.color.withValues(alpha: .25)),
            ),
            child: Stack(children: [
              PositionedDirectional(
                end: -14,
                bottom: -14,
                child: Opacity(opacity: .18, child: CategoryGlyph(iconKey: category.icon, color: category.color, size: 110)),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CategoryGlyph(iconKey: category.icon, color: category.color, size: 30),
                  const Spacer(),
                  Text(category.name, style: context.text.titleMedium),
                  if (category.requiresPrepTime) Text('يُجهّز حسب الطلب', style: context.text.bodySmall),
                ]),
              ),
            ]),
          ),
        ),
      );
}
