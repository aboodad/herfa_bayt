import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/herfa_motifs.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/repositories/repos.dart';

/// إدارة التصنيفات الديناميكية: إضافة وتعديل (الاسم، الأيقونة، اللون، إلزامية مدة التجهيز)،
/// إخفاء/إظهار، وإعادة الترتيب بالسحب والإفلات.
/// أي تغيير ينعكس لحظيًا على قوائم العملاء ونموذج إضافة المنتج لدى الأسر دون تحديث التطبيق.
/// مرتبط بـ: جدول categories، AdminRepository.saveCategory / reorderCategories.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  List<ProductCategory>? _cats;

  /// ألوان مقترحة من هوية التطبيق
  static const _palette = [
    AppColors.terracotta, AppColors.saffron, AppColors.clay, Color(0xFF6E4B6B),
    AppColors.indigo, AppColors.sage, Color(0xFFB5523B), Color(0xFF4F6D8A),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await Repos.catalog.categories(includeInactive: true);
    if (mounted) setState(() => _cats = c);
  }

  Future<void> _edit([ProductCategory? c]) async {
    final name = TextEditingController(text: c?.name);
    var icon = c?.icon ?? 'category';
    var color = c?.color ?? AppColors.terracotta;
    var prep = c?.requiresPrepTime ?? false;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(c == null ? 'تصنيف جديد' : 'تعديل التصنيف', style: ctx.text.titleLarge),
            const SizedBox(height: 14),
            // معاينة حية
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: color.withValues(alpha: .12), shape: BoxShape.circle, border: Border.all(color: color.withValues(alpha: .3))),
                child: Center(child: CategoryGlyph(iconKey: icon, color: color, size: 32)),
              ),
            ),
            const SizedBox(height: 14),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم التصنيف', hintText: 'مثال: ديكور منزلي')),
            const SizedBox(height: 14),
            Text('الأيقونة', style: ctx.text.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in CategoryGlyph.options.entries)
                ChoiceChip(
                  avatar: CategoryGlyph(iconKey: e.key, color: color, size: 18),
                  label: Text(e.value),
                  selected: icon == e.key,
                  onSelected: (_) => set(() => icon = e.key),
                ),
            ]),
            const SizedBox(height: 14),
            Text('اللون المميز', style: ctx.text.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 10, children: [
              for (final p in _palette)
                GestureDetector(
                  onTap: () => set(() => color = p),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: p,
                      shape: BoxShape.circle,
                      border: Border.all(color: p == color ? ctx.colors.onSurface : Colors.transparent, width: 2.5),
                    ),
                  ),
                ),
            ]),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('مدة التجهيز إلزامية'),
              subtitle: const Text('للمأكولات والطلبات المخصصة'),
              value: prep,
              onChanged: (v) => set(() => prep = v),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx, name.text.trim().isNotEmpty), child: const Text('حفظ')),
          ]),
        ),
      ),
    );
    if (ok != true) return;
    try {
      await Repos.admin.saveCategory(
        ProductCategory(
          id: c?.id ?? 0,
          name: name.text.trim(),
          icon: icon,
          color: color,
          sortOrder: c?.sortOrder ?? (_cats?.length ?? 0) + 1,
          isActive: c?.isActive ?? true,
          requiresPrepTime: prep,
        ),
        id: c?.id,
      );
      _load();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  Future<void> _reorder(int from, int to) async {
    final list = [..._cats!];
    list.insert(to > from ? to - 1 : to, list.removeAt(from));
    setState(() => _cats = list);
    try {
      await Repos.admin.reorderCategories(list.map((c) => c.id).toList());
    } catch (e) {
      if (mounted) Toast.error(context, e);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(onPressed: _edit, icon: const Icon(Icons.add_rounded), label: const Text('تصنيف جديد')),
        body: _cats == null
            ? const AppLoader()
            : ReorderableListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
                header: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text('اسحب لتغيير الترتيب. التصنيف المخفي لا يظهر للعملاء ولا في نموذج المنتج.', style: context.text.bodySmall),
                ),
                itemCount: _cats!.length,
                onReorder: _reorder,
                itemBuilder: (_, i) {
                  final c = _cats![i];
                  return Card(
                    key: ValueKey(c.id),
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: c.color.withValues(alpha: .12), shape: BoxShape.circle),
                        child: Center(child: CategoryGlyph(iconKey: c.icon, color: c.color, size: 22)),
                      ),
                      title: Text(c.name, style: context.text.titleSmall?.copyWith(color: c.isActive ? null : context.muted)),
                      subtitle: Text([if (!c.isActive) 'مخفي', if (c.requiresPrepTime) 'مدة تجهيز إلزامية'].join(' • ')),
                      onTap: () => _edit(c),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        Switch(
                          value: c.isActive,
                          onChanged: (v) async {
                            await Repos.admin.setCategoryActive(c.id, v);
                            _load();
                          },
                        ),
                        ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_indicator_rounded)),
                      ]),
                    ),
                  );
                },
              ),
      );
}
