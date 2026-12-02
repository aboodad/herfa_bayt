import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/herfa_motifs.dart';
import '../../core/widgets/pottery_3d.dart';
import '../../data/models/enums.dart';
import '../../data/repositories/repos.dart';
import '../../state/session_controller.dart';

/// شاشة الأسرة قبل اعتماد متجرها (قيد المراجعة / مرفوض / موقوف).
/// تتيح: تحديث الحالة، تعديل البيانات وإعادة الإرسال، مراسلة الإدارة، الخروج.
/// مرتبط بـ: دورة اعتماد الأسر (moderate_family)، المحادثات (family_admin).
class PendingScreen extends StatelessWidget {
  const PendingScreen({super.key});

  Future<void> _contactAdmin(BuildContext context) async {
    try {
      final id = await Repos.chat.start(type: ConversationType.familyAdmin, subject: 'استفسار عن اعتماد المتجر');
      if (context.mounted) context.push('/chat/$id');
    } catch (e) {
      if (context.mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final fam = session.myFamily;
    final status = fam?.status ?? FamilyStatus.pending;
    final (title, body) = switch (status) {
      FamilyStatus.rejected => ('لم يُعتمد متجرك', fam?.rejectionReason ?? 'راجع بيانات المتجر وأعد الإرسال.'),
      FamilyStatus.suspended => ('المتجر موقوف مؤقتًا', 'تواصل مع الإدارة لمعرفة التفاصيل.'),
      _ => ('متجرك قيد المراجعة', 'تراجع الإدارة بيانات "${fam?.storeName ?? ''}" عادةً خلال يوم عمل. سيصلك إشعار فور الاعتماد.'),
    };

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: session.refresh,
          child: ListView(padding: Insets.screen.copyWith(top: 24), children: [
            Row(children: [
              const HerfaLogo(size: 22),
              const Spacer(),
              IconButton(onPressed: session.signOut, icon: const Icon(Icons.logout_rounded), tooltip: 'خروج'),
            ]),
            const SizedBox(height: 20),
            Center(child: Pottery3D(size: 170, color: status.color, smoke: status == FamilyStatus.pending)),
            const SizedBox(height: 20),
            Center(child: StatusPill(label: status.label, color: status.color)),
            const SizedBox(height: 14),
            Text(title, style: context.text.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(body, style: context.text.bodyLarge?.copyWith(color: context.muted), textAlign: TextAlign.center),
            const SizedBox(height: 32),
            if (status == FamilyStatus.rejected) ...[
              FilledButton.icon(
                onPressed: () => context.push('/store-setup'),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('تعديل البيانات وإعادة الإرسال'),
              ),
              const SizedBox(height: 12),
            ],
            OutlinedButton.icon(
              onPressed: () => _contactAdmin(context),
              icon: const Icon(Icons.support_agent_outlined),
              label: const Text('تواصل مع الإدارة'),
            ),
            const SizedBox(height: 12),
            TextButton.icon(onPressed: session.refresh, icon: const Icon(Icons.refresh_rounded), label: const Text('تحديث الحالة')),
          ]),
        ),
      ),
    );
  }
}
