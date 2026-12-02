import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/whatsapp_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/models/enums.dart';
import '../../../data/repositories/repos.dart';

/// اعتماد الأسر المنتجة وإدارتها: طابور "بانتظار الاعتماد" + كل الأسر حسب الحالة.
/// القرار يصل للأسرة كإشعار، والرفض يتطلب سببًا يظهر لها في شاشة الانتظار.
/// مرتبط بـ: AdminRepository.families / moderateFamily، الدالة moderate_family.
class FamiliesScreen extends StatefulWidget {
  const FamiliesScreen({super.key});

  @override
  State<FamiliesScreen> createState() => _FamiliesScreenState();
}

class _FamiliesScreenState extends State<FamiliesScreen> {
  FamilyStatus? _status = FamilyStatus.pending;
  late Future<List<Family>> _future = Repos.admin.families(status: _status);
  void _reload() => setState(() => _future = Repos.admin.families(status: _status));

  Future<void> _decide(Family f, bool approve) async {
    String? reason;
    if (!approve) {
      reason = await askReason(context, title: 'سبب رفض المتجر', quick: const ['بيانات غير مكتملة', 'رقم واتساب غير صحيح', 'صور غير مناسبة', 'نشاط غير منزلي']);
      if (reason == null) return;
    }
    try {
      await Repos.admin.moderateFamily(f.id, approve, reason: reason);
      _reload();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  Future<void> _message(Family f) async {
    try {
      final id = await Repos.chat.start(type: ConversationType.familyAdmin, familyId: f.id, subject: 'رسالة من الإدارة');
      if (mounted) context.push('/chat/$id');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(
          height: 56,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            scrollDirection: Axis.horizontal,
            children: [
              for (final s in [...FamilyStatus.values, null])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(s?.label ?? 'الكل'),
                    selected: _status == s,
                    onSelected: (_) {
                      _status = s;
                      _reload();
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: AsyncView<List<Family>>(
            future: _future,
            onRetry: _reload,
            isEmpty: (l) => l.isEmpty,
            empty: const EmptyState(icon: Icons.storefront_outlined, title: 'لا توجد أسر في هذه الحالة'),
            builder: (list) => ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final f = list[i];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        AppAvatar(url: f.avatarUrl, name: f.storeName, size: 48),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(f.storeName, style: context.text.titleSmall),
                            Text('${f.cityName ?? ''} • سُجل ${f.createdAt == null ? '' : Fmt.date(f.createdAt!)}', style: context.text.bodySmall),
                          ]),
                        ),
                        StatusPill(label: f.status.label, color: f.status.color, dense: true),
                      ]),
                      if (f.bio?.isNotEmpty ?? false) ...[const SizedBox(height: 10), Text(f.bio!, style: context.text.bodyMedium)],
                      if (f.story?.isNotEmpty ?? false) ...[const SizedBox(height: 6), Text(f.story!, style: context.text.bodySmall)],
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, children: [
                        ActionChip(
                          avatar: const Icon(Icons.chat_outlined, size: 16, color: AppColors.whatsapp),
                          label: Text(f.whatsappNumber, textDirection: TextDirection.ltr),
                          onPressed: () => WhatsAppService.open(f.whatsappNumber, 'مرحبًا ${f.storeName}، معك إدارة حِرفة وبيت'),
                        ),
                        ActionChip(avatar: const Icon(Icons.mail_outline_rounded, size: 16), label: const Text('مراسلة داخلية'), onPressed: () => _message(f)),
                        if (f.status == FamilyStatus.approved)
                          ActionChip(avatar: const Icon(Icons.visibility_outlined, size: 16), label: const Text('المتجر'), onPressed: () => context.push('/family-store/${f.id}')),
                      ]),
                      if (f.rejectionReason != null) Text('سبب سابق: ${f.rejectionReason}', style: context.text.bodySmall?.copyWith(color: AppColors.error)),
                      if (f.status == FamilyStatus.pending) ...[
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(child: BusyButton(label: 'اعتماد', icon: Icons.verified_rounded, color: AppColors.success, onPressed: () => _decide(f, true))),
                          const SizedBox(width: 10),
                          Expanded(child: BusyButton(label: 'رفض', outlined: true, onPressed: () => _decide(f, false))),
                        ]),
                      ],
                    ]),
                  ),
                );
              },
            ),
          ),
        ),
      ]);
}
