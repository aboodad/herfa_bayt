import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/herfa_motifs.dart';
import '../../../data/models/enums.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/cart_controller.dart';
import '../../../state/session_controller.dart';
import '../../../state/theme_controller.dart';

/// الإعدادات المشتركة: الملف الشخصي، المظهر (فاتح/ليلي)، الصفحات الثابتة، الخروج، حذف الحساب.
/// حذف الحساب مطلب من متجري Google وApple (الدالة delete_my_account).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _delete(BuildContext context) async {
    final ok = await confirmAction(
      context,
      title: 'حذف الحساب نهائيًا؟',
      message: 'ستُحذف بياناتك الشخصية ومفضلتك وعناوينك. تبقى الطلبات السابقة محفوظة عند الأسر بدون ربط بحسابك.',
      confirm: 'حذف نهائي',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await Repos.auth.deleteAccount();
      if (context.mounted) {
        Provider.of<CartController>(context, listen: false).clear();
        await Provider.of<SessionController>(context, listen: false).refresh();
      }
    } catch (e) {
      if (context.mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final theme = context.watch<ThemeController>();
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(padding: Insets.screen.copyWith(bottom: 32), children: [
        _Section('الحساب'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.person_outline_rounded),
          title: const Text('تعديل الملف الشخصي'),
          onTap: () => context.push('/profile-edit'),
        ),
        if (session.isGuest)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.verified_user_outlined, color: AppColors.success),
            title: const Text('توثيق الحساب'),
            onTap: () => context.push('/upgrade'),
          ),
        _Section('المظهر'),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('فاتح')),
            ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('ليلي')),
            ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.settings_suggest_outlined), label: Text('النظام')),
          ],
          selected: {theme.mode},
          onSelectionChanged: (s) => theme.set(s.first),
        ),
        _Section('عن التطبيق'),
        for (final p in const [('about', 'من نحن'), ('faq', 'الأسئلة الشائعة'), ('terms', 'الشروط والأحكام'), ('privacy', 'سياسة الخصوصية')])
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.article_outlined),
            title: Text(p.$2),
            onTap: () => context.push('/page/${p.$1}'),
          ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () async {
            Provider.of<CartController>(context, listen: false).clear();
            await session.signOut();
          },
          icon: const Icon(Icons.logout_rounded),
          label: const Text('تسجيل الخروج'),
        ),
        if (session.role != UserRole.admin) ...[
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => _delete(context),
            child: const Text('حذف الحساب'),
          ),
        ],
        const SizedBox(height: 28),
        const Center(child: HerfaLogo(size: 20)),
        const SizedBox(height: 6),
        Center(child: Text('الإصدار 1.0.0 • مشروع تخرج', style: context.text.bodySmall)),
      ]),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(title, style: context.text.labelMedium?.copyWith(color: AppColors.terracotta)),
      );
}
