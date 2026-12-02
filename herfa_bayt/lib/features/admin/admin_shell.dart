import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/herfa_motifs.dart';
import '../../state/session_controller.dart';
import '../shared/chat/conversations_screen.dart';
import '../shared/widgets/header_actions.dart';
import 'screens/admin_ads_screen.dart';
import 'screens/admin_dashboard.dart';
import 'screens/admin_orders_screen.dart';
import 'screens/app_settings_screen.dart';
import 'screens/audit_log_screen.dart';
import 'screens/broadcast_screen.dart';
import 'screens/categories_screen.dart';
import 'screens/families_screen.dart';
import 'screens/product_review_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/users_screen.dart';

/// قسم في لوحة الأدمن
class _Section {
  const _Section(this.label, this.icon, this.builder);
  final String label;
  final IconData icon;
  final Widget Function(void Function(int) open) builder;
}

/// لوحة تحكم الأدمن المتجاوبة:
///  - شاشة عريضة (تابلت/ويب ≥ 900px): شريط تنقل جانبي ثابت
///  - جوال: قائمة جانبية منبثقة (Drawer)
/// مرتبط بـ: كل شاشات features/admin/screens.
class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  late final List<_Section> _sections = [
    _Section('الإحصائيات', Icons.insights_outlined, (open) => AdminDashboard(onOpen: open)),
    _Section('مراجعة المنتجات', Icons.fact_check_outlined, (_) => const ProductReviewScreen()),
    _Section('الأسر المنتجة', Icons.storefront_outlined, (_) => const FamiliesScreen()),
    _Section('الطلبات', Icons.receipt_long_outlined, (_) => const AdminOrdersScreen()),
    _Section('التصنيفات', Icons.category_outlined, (_) => const CategoriesScreen()),
    _Section('الإعلانات والكوبونات', Icons.campaign_outlined, (_) => const AdminAdsScreen()),
    _Section('المستخدمون', Icons.people_outline_rounded, (_) => const UsersScreen()),
    _Section('البلاغات', Icons.flag_outlined, (_) => const ReportsScreen()),
    _Section('الدعم', Icons.support_agent_outlined, (_) => const ConversationsScreen(embedded: true, onlySupport: true)),
    _Section('بث الإشعارات', Icons.send_to_mobile_outlined, (_) => const BroadcastScreen()),
    _Section('إعدادات التطبيق', Icons.admin_panel_settings_outlined, (_) => const AppSettingsScreen()),
    _Section('سجل التدقيق', Icons.history_rounded, (_) => const AuditLogScreen()),
  ];

  void _open(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final session = Provider.of<SessionController>(context, listen: false);
    final section = _sections[_index];
    final content = KeyedSubtree(key: ValueKey(_index), child: section.builder(_open));

    final appBar = AppBar(
      title: Text(section.label),
      actions: [
        const NotificationBell(),
        IconButton(tooltip: 'خروج', onPressed: session.signOut, icon: const Icon(Icons.logout_rounded)),
      ],
    );

    if (wide) {
      return Scaffold(
        body: Row(children: [
          Container(
            width: 250,
            decoration: BoxDecoration(color: context.colors.surface, border: BorderDirectional(end: BorderSide(color: context.line))),
            child: SafeArea(child: _Menu(sections: _sections, index: _index, onTap: _open)),
          ),
          Expanded(child: Scaffold(appBar: appBar, body: content)),
        ]),
      );
    }
    return Scaffold(
      appBar: appBar,
      drawer: Drawer(child: SafeArea(child: _Menu(sections: _sections, index: _index, onTap: (i) {
        Navigator.pop(context);
        _open(i);
      }))),
      body: content,
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({required this.sections, required this.index, required this.onTap});
  final List<_Section> sections;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Column(children: [
        const Padding(padding: EdgeInsets.fromLTRB(20, 20, 20, 8), child: Align(alignment: AlignmentDirectional.centerStart, child: HerfaLogo(size: 22))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Align(alignment: AlignmentDirectional.centerStart, child: Text('لوحة الإدارة', style: context.text.bodySmall)),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.builder(
            itemCount: sections.length,
            itemBuilder: (_, i) {
              final selected = i == index;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                child: ListTile(
                  dense: true,
                  selected: selected,
                  selectedTileColor: AppColors.terracotta.withValues(alpha: .10),
                  selectedColor: AppColors.terracottaDeep,
                  shape: const RoundedRectangleBorder(borderRadius: Radii.field),
                  leading: Icon(sections[i].icon, size: 20),
                  title: Text(sections[i].label, style: context.text.titleSmall?.copyWith(color: selected ? AppColors.terracottaDeep : null)),
                  onTap: () => onTap(i),
                ),
              );
            },
          ),
        ),
        const Padding(padding: EdgeInsets.all(16), child: SaduBand(height: 10, opacity: .5)),
      ]);
}
