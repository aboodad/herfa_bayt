import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/cart_controller.dart';

/// أيقونة مع شارة رقمية صغيرة
class BadgeIcon extends StatelessWidget {
  const BadgeIcon({super.key, required this.icon, required this.count, required this.onTap, this.tooltip});
  final IconData icon;
  final int count;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Badge(
          isLabelVisible: count > 0,
          backgroundColor: AppColors.terracotta,
          label: Text(count > 9 ? '+9' : '$count'),
          child: Icon(icon),
        ),
      );
}

/// جرس الإشعارات بعدد غير المقروء لحظيًا (Realtime).
/// البث يُنشأ مرة واحدة فقط حتى لا تُفتح قناة جديدة مع كل إعادة بناء.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});
  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  late final Stream<int> _unread = Repos.notifications.unreadCount();

  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
        stream: _unread,
        builder: (_, snap) => BadgeIcon(
          icon: Icons.notifications_none_rounded,
          count: snap.data ?? 0,
          tooltip: 'الإشعارات',
          onTap: () => context.push('/notifications'),
        ),
      );
}

/// أيقونة السلة بعدد الأصناف
class CartButton extends StatelessWidget {
  const CartButton({super.key});
  @override
  Widget build(BuildContext context) => BadgeIcon(
        icon: Icons.shopping_bag_outlined,
        count: context.watch<CartController>().count,
        tooltip: 'السلة',
        onTap: () => context.push('/cart'),
      );
}

/// أيقونة المحادثات
class ChatsButton extends StatelessWidget {
  const ChatsButton({super.key});
  @override
  Widget build(BuildContext context) =>
      IconButton(tooltip: 'المحادثات', onPressed: () => context.push('/chats'), icon: const Icon(Icons.chat_bubble_outline_rounded));
}
