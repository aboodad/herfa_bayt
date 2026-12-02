import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/social_models.dart';
import '../../../data/repositories/repos.dart';

/// مركز الإشعارات داخل التطبيق: إشعارات شخصية (طلبات، منتجات، محادثات) + بث الإدارة.
/// الضغط على إشعار يعلّمه مقروءًا ويفتح الشاشة المرتبطة به.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<AppNotification>> _future = Repos.notifications.inbox();
  void _reload() => setState(() => _future = Repos.notifications.inbox());

  static IconData _icon(String type) => switch (type) {
        'order' => Icons.receipt_long_outlined,
        'product' => Icons.inventory_2_outlined,
        'family' => Icons.storefront_outlined,
        'chat' => Icons.chat_bubble_outline_rounded,
        'review' => Icons.star_outline_rounded,
        'ad' => Icons.campaign_outlined,
        'report' => Icons.flag_outlined,
        'broadcast' => Icons.campaign_rounded,
        _ => Icons.notifications_none_rounded,
      };

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('الإشعارات'),
          actions: [
            TextButton(
              onPressed: () async {
                await Repos.notifications.markAllRead();
                _reload();
              },
              child: const Text('قراءة الكل'),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () async => _reload(),
          child: AsyncView<List<AppNotification>>(
            future: _future,
            onRetry: _reload,
            isEmpty: (l) => l.isEmpty,
            empty: const EmptyState(icon: Icons.notifications_none_rounded, title: 'لا توجد إشعارات'),
            builder: (list) => ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: list.length,
              separatorBuilder: (_, __) => Divider(color: context.line, indent: 72),
              itemBuilder: (_, i) {
                final n = list[i];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  tileColor: n.isRead ? null : AppColors.terracotta.withValues(alpha: .05),
                  leading: CircleAvatar(
                    backgroundColor: (n.type == 'broadcast' ? AppColors.indigo : AppColors.terracotta).withValues(alpha: .12),
                    child: Icon(_icon(n.type), color: n.type == 'broadcast' ? AppColors.indigo : AppColors.terracotta, size: 20),
                  ),
                  title: Text(n.title, style: context.text.titleSmall?.copyWith(fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w800)),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (n.body.isNotEmpty) Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                    Text(Fmt.ago(n.createdAt), style: context.text.bodySmall),
                  ]),
                  onTap: () {
                    if (!n.isRead && n.id > 0) Repos.notifications.markRead(n.id).ignore();
                    if (n.data.isNotEmpty) NotificationService.openFromData(n.data);
                  },
                ).animate(delay: (30 * (i % 12)).ms).fadeIn();
              },
            ),
          ),
        ),
      );
}
