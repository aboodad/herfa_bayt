import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/social_models.dart';
import '../../../data/repositories/repos.dart';

/// طابور البلاغات: عرض الموضوع المُبلغ عنه، فتحه، ثم إغلاق البلاغ بقرار وملاحظة.
/// عند وجود بلاغ على محادثة يُسمح للأدمن بقراءتها (سياسة can_access_conversation).
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  ReportStatus? _status = ReportStatus.open;
  late Future<List<Report>> _future = Repos.admin.reports(status: _status);
  void _reload() => setState(() => _future = Repos.admin.reports(status: _status));

  void _openTarget(Report r) {
    switch (r.targetType) {
      case ReportTarget.product:
        context.push('/product/${r.targetId}');
      case ReportTarget.family:
        context.push('/family-store/${r.targetId}');
      case ReportTarget.order:
        context.push('/order/${r.targetId}');
      case ReportTarget.conversation:
        context.push('/chat/${r.targetId}');
      default:
        Toast.show(context, 'المعرّف: ${r.targetId}');
    }
  }

  Future<void> _resolve(Report r, ReportStatus status) async {
    final note = await askReason(
      context,
      title: status == ReportStatus.resolved ? 'الإجراء المتخذ' : 'سبب رفض البلاغ',
      quick: status == ReportStatus.resolved ? const ['تم إخفاء المنتج', 'تم إيقاف الحساب', 'تم التواصل مع الأسرة وحل المشكلة'] : const ['لا توجد مخالفة'],
    );
    if (note == null) return;
    try {
      await Repos.admin.resolveReport(r.id, status, note: note);
      _reload();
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
              for (final s in [...ReportStatus.values, null])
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
          child: AsyncView<List<Report>>(
            future: _future,
            onRetry: _reload,
            isEmpty: (l) => l.isEmpty,
            empty: const EmptyState(icon: Icons.flag_outlined, title: 'لا توجد بلاغات'),
            builder: (list) => ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final r = list[i];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        StatusPill(label: r.targetType.label, color: context.colors.primary, dense: true),
                        const SizedBox(width: 8),
                        StatusPill(label: r.status.label, color: r.status.color, dense: true),
                        const Spacer(),
                        Text(Fmt.ago(r.createdAt), style: context.text.bodySmall),
                      ]),
                      const SizedBox(height: 10),
                      Text(r.reason, style: context.text.titleSmall),
                      if (r.details != null) Text(r.details!, style: context.text.bodySmall),
                      if (r.adminNote != null) Text('قرار الإدارة: ${r.adminNote}', style: context.text.bodySmall),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, children: [
                        ActionChip(avatar: const Icon(Icons.open_in_new_rounded, size: 16), label: const Text('فتح المحتوى'), onPressed: () => _openTarget(r)),
                        if (r.status == ReportStatus.open) ...[
                          ActionChip(label: const Text('تمت المعالجة'), onPressed: () => _resolve(r, ReportStatus.resolved)),
                          ActionChip(label: const Text('رفض البلاغ'), onPressed: () => _resolve(r, ReportStatus.dismissed)),
                        ],
                      ]),
                    ]),
                  ),
                );
              },
            ),
          ),
        ),
      ]);
}
