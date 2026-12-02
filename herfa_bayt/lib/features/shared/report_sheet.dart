import 'package:flutter/material.dart';

import '../../core/widgets/common.dart';
import '../../data/models/enums.dart';
import '../../data/repositories/repos.dart';

/// نافذة الإبلاغ عن منتج أو أسرة أو محادثة أو طلب.
/// البلاغ يصل لطابور البلاغات عند الأدمن مع إشعار فوري (المشغل reports_notify).
Future<void> showReportSheet(BuildContext context, {required ReportTarget target, required String targetId}) async {
  final reason = await askReason(
    context,
    title: 'إبلاغ عن ${target.label}',
    hint: 'وضّح المشكلة باختصار',
    quick: const ['محتوى مخالف', 'صور غير حقيقية', 'سعر مضلل', 'إساءة في التعامل', 'احتيال'],
  );
  if (reason == null || !context.mounted) return;
  try {
    await Repos.customer.report(target: target, targetId: targetId, reason: reason);
    if (context.mounted) Toast.show(context, 'وصل بلاغك للإدارة، شكرًا لك');
  } catch (e) {
    if (context.mounted) Toast.error(context, e);
  }
}
