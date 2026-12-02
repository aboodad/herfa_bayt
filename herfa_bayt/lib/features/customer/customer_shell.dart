import 'package:flutter/material.dart';

import 'catalog/categories_tab.dart';
import 'catalog/offers_screen.dart';
import 'home/home_screen.dart';
import 'orders/my_orders_tab.dart';
import 'profile/account_tab.dart';

/// الهيكل الرئيسي لواجهة العميل: شريط تنقل سفلي بخمسة عناصر.
/// IndexedStack يحافظ على حالة كل تبويب (موضع التمرير) عند التنقل بينها.
class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _index = 0;

  static const _tabs = [HomeScreen(), CategoriesTab(), OffersScreen(asTab: true), MyOrdersTab(), AccountTab()];

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _index, children: _tabs),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'الرئيسية'),
            NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'التصنيفات'),
            NavigationDestination(icon: Icon(Icons.local_offer_outlined), selectedIcon: Icon(Icons.local_offer_rounded), label: 'العروض'),
            NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long_rounded), label: 'طلباتي'),
            NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'حسابي'),
          ],
        ),
      );
}
