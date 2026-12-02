import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/herfa_motifs.dart';
import '../../../state/session_controller.dart';

/// "حسابي" للعميل: البطاقة الشخصية، توثيق حساب الضيف، المفضلة، العناوين، المحادثات، الإعدادات.
class AccountTab extends StatelessWidget {
  const AccountTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionController>();
    final p = s.profile;
    return Scaffold(
      appBar: AppBar(title: const Text('حسابي')),
      body: ListView(padding: Insets.screen.copyWith(bottom: 24), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              AppAvatar(url: p?.avatarUrl, name: p?.displayName ?? '', size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p?.displayName ?? '', style: context.text.titleMedium),
                  Text(p?.phone ?? '', style: context.text.bodySmall, textDirection: TextDirection.ltr),
                  if (s.isGuest) const StatusPill(label: 'حساب ضيف', color: AppColors.warning, dense: true),
                ]),
              ),
              IconButton(onPressed: () => context.push('/profile-edit'), icon: const Icon(Icons.edit_outlined)),
            ]),
          ),
        ),
        if (s.isGuest) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.saffron.withValues(alpha: .14), borderRadius: Radii.card),
            child: Row(children: [
              const Icon(Icons.verified_user_outlined, color: AppColors.clay),
              const SizedBox(width: 10),
              const Expanded(child: Text('وثّق حسابك لتفتح المحادثات والتقييمات والمفضلة، وتحفظ طلباتك على أي جهاز.')),
              TextButton(onPressed: () => context.push('/upgrade'), child: const Text('توثيق')),
            ]),
          ),
        ],
        const SizedBox(height: 12),
        _Tile(icon: Icons.favorite_border_rounded, title: 'المفضلة', onTap: () => context.push('/favorites')),
        _Tile(icon: Icons.place_outlined, title: 'عناويني', onTap: () => context.push('/addresses')),
        _Tile(icon: Icons.chat_bubble_outline_rounded, title: 'المحادثات', onTap: () => context.push('/chats')),
        _Tile(icon: Icons.notifications_none_rounded, title: 'الإشعارات', onTap: () => context.push('/notifications')),
        _Tile(icon: Icons.settings_outlined, title: 'الإعدادات', onTap: () => context.push('/settings')),
        const SizedBox(height: 24),
        const SaduBand(height: 12, opacity: .5),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.onTap});
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: AppColors.terracotta),
          title: Text(title, style: context.text.titleSmall),
          trailing: Icon(Icons.chevron_left_rounded, color: context.muted),
          onTap: onTap,
        ),
        Divider(color: context.line),
      ]);
}
