import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/widgets/common.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/order_models.dart';
import '../../../data/repositories/repos.dart';
import '../../shared/orders/order_widgets.dart';

/// مراقبة كل الطلبات في المنصة مع بحث برقم الطلب أو اسم العميل وفلتر الحالة.
/// الضغط على طلب يفتح التفاصيل مع صلاحيات الأدمن (إلغاء/إكمال في النزاعات).
class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  OrderStatus? _status;
  String _search = '';
  Timer? _debounce;
  late Future<List<Order>> _future = Repos.orders.allOrders();
  void _reload() => setState(() => _future = Repos.orders.allOrders(status: _status, search: _search));

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: TextField(
            decoration: const InputDecoration(hintText: 'ابحث برقم الطلب أو اسم العميل', prefixIcon: Icon(Icons.search_rounded), isDense: true),
            onChanged: (v) {
              _search = v;
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), _reload);
            },
          ),
        ),
        SizedBox(
          height: 56,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            scrollDirection: Axis.horizontal,
            children: [
              for (final s in [null, ...OrderStatus.values])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(s?.label ?? 'الكل'),
                    selected: _status == s,
                    onSelected: (_) {
                      _status = s;
                      _reload();
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => _reload(),
            child: AsyncView<List<Order>>(
              future: _future,
              onRetry: _reload,
              isEmpty: (l) => l.isEmpty,
              empty: const EmptyState(icon: Icons.receipt_long_outlined, title: 'لا توجد طلبات'),
              builder: (list) => ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => OrderCard(order: list[i], showCustomer: true, index: i),
              ),
            ),
          ),
        ),
      ]);
}
