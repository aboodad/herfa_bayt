import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/user_models.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';

/// دفتر العناوين: إضافة عنوان (المنزل/العمل)، تعيين الافتراضي، الحذف.
/// العنوان الافتراضي يُملأ تلقائيًا في شاشة إتمام الطلب.
class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  late Future<List<Address>> _future = Repos.customer.addresses();
  void _reload() => setState(() => _future = Repos.customer.addresses());

  Future<void> _add() async {
    final label = TextEditingController(text: 'المنزل');
    final details = TextEditingController();
    int? city = Provider.of<SessionController>(context, listen: false).profile?.cityId;
    bool isDefault = true;
    final cities = Provider.of<SessionController>(context, listen: false).cities;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('عنوان جديد', style: ctx.text.titleLarge),
            const SizedBox(height: 14),
            Wrap(spacing: 8, children: [
              for (final l in ['المنزل', 'العمل', 'بيت الأهل'])
                ChoiceChip(label: Text(l), selected: label.text == l, onSelected: (_) => set(() => label.text = l)),
            ]),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: city,
              decoration: const InputDecoration(labelText: 'المدينة'),
              items: [for (final c in cities) DropdownMenuItem(value: c.id, child: Text(c.name))],
              onChanged: (v) => set(() => city = v),
            ),
            const SizedBox(height: 12),
            TextField(controller: details, maxLines: 2, decoration: const InputDecoration(labelText: 'الحي والشارع وأقرب معلم')),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('العنوان الافتراضي'), value: isDefault, onChanged: (v) => set(() => isDefault = v)),
            FilledButton(onPressed: () => Navigator.pop(ctx, details.text.trim().isNotEmpty), child: const Text('حفظ')),
          ]),
        ),
      ),
    );
    if (ok != true) return;
    try {
      await Repos.customer.addAddress(label: label.text, details: details.text.trim(), cityId: city, isDefault: isDefault);
      _reload();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('عناويني')),
        floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add_location_alt_outlined), label: const Text('إضافة عنوان')),
        body: AsyncView<List<Address>>(
          future: _future,
          onRetry: _reload,
          isEmpty: (l) => l.isEmpty,
          empty: const EmptyState(icon: Icons.place_outlined, title: 'لا توجد عناوين محفوظة'),
          builder: (list) => ListView.separated(
            padding: Insets.screen.copyWith(top: 12, bottom: 90),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final a = list[i];
              return Card(
                child: ListTile(
                  leading: Icon(a.isDefault ? Icons.home_rounded : Icons.place_outlined, color: AppColors.terracotta),
                  title: Row(children: [
                    Text(a.label, style: context.text.titleSmall),
                    if (a.isDefault) ...[const SizedBox(width: 8), const StatusPill(label: 'افتراضي', color: AppColors.success, dense: true)],
                  ]),
                  subtitle: Text(a.fullText),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      v == 'default' ? await Repos.customer.setDefaultAddress(a.id) : await Repos.customer.deleteAddress(a.id);
                      _reload();
                    },
                    itemBuilder: (_) => [
                      if (!a.isDefault) const PopupMenuItem(value: 'default', child: Text('تعيين كافتراضي')),
                      const PopupMenuItem(value: 'delete', child: Text('حذف')),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
}
