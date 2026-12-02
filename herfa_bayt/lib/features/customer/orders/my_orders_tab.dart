import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/order_models.dart';
import '../../../data/repositories/repos.dart';
import '../../shared/orders/order_widgets.dart';

/// "طلباتي": الطلبات الجارية والسابقة في تبويبين.
/// مرتبط بـ: OrderRepository.myOrders، تفاصيل الطلب.
class MyOrdersTab extends StatefulWidget {
  const MyOrdersTab({super.key});

  @override
  State<MyOrdersTab> createState() => _MyOrdersTabState();
}

class _MyOrdersTabState extends State<MyOrdersTab> {
  late Future<List<Order>> _future = Repos.orders.myOrders();
  void _reload() => setState(() => _future = Repos.orders.myOrders());

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('طلباتي'),
            bottom: const TabBar(tabs: [Tab(text: 'الجارية'), Tab(text: 'السابقة')]),
          ),
          body: AsyncView<List<Order>>(
            future: _future,
            onRetry: _reload,
            builder: (orders) {
              Widget list(List<Order> l, String empty) => RefreshIndicator(
                    onRefresh: () async => _reload(),
                    child: l.isEmpty
                        ? ListView(children: [SizedBox(height: 420, child: EmptyState(icon: Icons.receipt_long_outlined, title: empty))])
                        : ListView.separated(
                            padding: Insets.screen.copyWith(top: 16, bottom: 24),
                            itemCount: l.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
                            itemBuilder: (_, i) => OrderCard(order: l[i], index: i),
                          ),
                  );
              return TabBarView(children: [
                list(orders.where((o) => o.status.isOpen).toList(), 'لا توجد طلبات جارية'),
                list(orders.where((o) => !o.status.isOpen).toList(), 'لا توجد طلبات سابقة'),
              ]);
            },
          ),
        ),
      );
}
