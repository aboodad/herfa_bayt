import 'package:flutter/material.dart';

import '../shared/chat/conversations_screen.dart';
import 'dashboard/family_dashboard_tab.dart';
import 'orders/family_orders_tab.dart';
import 'products/family_products_tab.dart';
import 'store/store_tab.dart';

/// الهيكل الرئيسي لبوابة الأسرة المنتجة: ملخص، الطلبات، المنتجات، المحادثات، المتجر.
class FamilyShell extends StatefulWidget {
  const FamilyShell({super.key});

  @override
  State<FamilyShell> createState() => _FamilyShellState();
}

class _FamilyShellState extends State<FamilyShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _index, children: [
          FamilyDashboardTab(onOpenTab: (i) => setState(() => _index = i)),
          const FamilyOrdersTab(),
          const FamilyProductsTab(),
          const ConversationsScreen(),
          const StoreTab(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard_rounded), label: 'الملخص'),
            NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long_rounded), label: 'الطلبات'),
            NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2_rounded), label: 'منتجاتي'),
            NavigationDestination(icon: Icon(Icons.chat_bubble_outline_rounded), selectedIcon: Icon(Icons.chat_bubble_rounded), label: 'المحادثات'),
            NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront_rounded), label: 'المتجر'),
          ],
        ),
      );
}
