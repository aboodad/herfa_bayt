import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/order_models.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';
import '../../shared/orders/order_widgets.dart';

/// إدارة الطلبات الواردة للأسرة مع فلتر الحالة.
/// القائمة تتحدث لحظيًا: أي طلب جديد يظهر فورًا دون سحب للتحديث (Realtime).
/// الضغط على طلب يفتح تفاصيله مع أزرار تغيير الحالة.
class FamilyOrdersTab extends StatefulWidget {
  const FamilyOrdersTab({super.key});

  @override
  State<FamilyOrdersTab> createState() => _FamilyOrdersTabState();
}

class _FamilyOrdersTabState extends State<FamilyOrdersTab> {
  static const _filters = <String, List<OrderStatus>?>{
    'النشطة': [OrderStatus.newOrder, OrderStatus.preparing, OrderStatus.ready],
    'جديدة': [OrderStatus.newOrder],
    'قيد التجهيز': [OrderStatus.preparing],
    'جاهزة': [OrderStatus.ready],
    'مكتملة': [OrderStatus.completed],
    'ملغاة': [OrderStatus.cancelled, OrderStatus.rejected],
    'الكل': null,
  };

  String _filter = 'النشطة';
  List<Order>? _orders;
  StreamSubscription? _live;
  late final String _familyId = Provider.of<SessionController>(context, listen: false).myFamily!.id;

  @override
  void initState() {
    super.initState();
    _load();
    _live = Repos.orders.familyOrdersStream(_familyId).skip(1).listen((_) => _load());
  }

  Future<void> _load() async {
    try {
      final list = await Repos.orders.familyOrders(_familyId, statuses: _filters[_filter]);
      if (mounted) setState(() => _orders = list);
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  void dispose() {
    _live?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الطلبات')),
        body: Column(children: [
          SizedBox(
            height: 52,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              scrollDirection: Axis.horizontal,
              children: [
                for (final f in _filters.keys)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(f),
                      selected: _filter == f,
                      onSelected: (_) {
                        setState(() {
                          _filter = f;
                          _orders = null;
                        });
                        _load();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _orders == null
                ? const AppLoader()
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _orders!.isEmpty
                        ? ListView(children: const [SizedBox(height: 380, child: EmptyState(icon: Icons.receipt_long_outlined, title: 'لا توجد طلبات هنا'))])
                        : ListView.separated(
                            padding: Insets.screen.copyWith(top: 8, bottom: 24),
                            itemCount: _orders!.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
                            itemBuilder: (_, i) => OrderCard(order: _orders![i], showCustomer: true, index: i),
                          ),
                  ),
          ),
        ]),
      );
}
