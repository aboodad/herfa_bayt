import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/json_utils.dart';
import '../../../data/repositories/repos.dart';

/// سجل التدقيق: كل قرار إداري (اعتماد/رفض/إيقاف/تعديل إعدادات/بث) مع الوقت والسبب.
/// يُكتب تلقائيًا من دوال الخادم (log_audit) ولا يمكن تعديله من التطبيق.
class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  late Future<List<Json>> _future = Repos.admin.auditLog();

  static const _actions = {
    'approve': ('اعتماد', AppColors.success),
    'reject': ('رفض', AppColors.error),
    'suspended': ('إيقاف', AppColors.error),
    'active': ('تفعيل', AppColors.success),
    'update': ('تعديل', AppColors.info),
    'broadcast': ('بث', AppColors.indigo),
    'resolved': ('معالجة بلاغ', AppColors.success),
    'dismissed': ('رفض بلاغ', AppColors.inkMuted),
  };

  static const _entities = {
    'product': 'منتج',
    'family': 'أسرة',
    'ad': 'إعلان',
    'user': 'مستخدم',
    'report': 'بلاغ',
    'app_settings': 'الإعدادات',
    'broadcasts': 'إشعار عام',
  };

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () async => setState(() => _future = Repos.admin.auditLog()),
        child: AsyncView<List<Json>>(
          future: _future,
          isEmpty: (l) => l.isEmpty,
          empty: const EmptyState(icon: Icons.history_rounded, title: 'السجل فارغ'),
          builder: (list) => ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: list.length,
            separatorBuilder: (_, __) => Divider(color: context.line),
            itemBuilder: (_, i) {
              final l = list[i];
              final a = _actions[l['action']] ?? (l['action'].toString(), AppColors.inkMuted);
              final details = asJson(l['details']) ?? {};
              final note = details['reason'] ?? details['note'] ?? details['key'];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: StatusPill(label: a.$1, color: a.$2, dense: true),
                title: Text('${_entities[l['entity']] ?? l['entity']} ${l['entity'] == 'app_settings' ? '(${l['entity_id']})' : ''}'),
                subtitle: note == null ? null : Text('$note'),
                trailing: Text(Fmt.dateTime(asDate(l['created_at'])!), style: context.text.bodySmall),
              );
            },
          ),
        ),
      );
}
