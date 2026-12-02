import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/json_utils.dart';
import '../../../data/repositories/repos.dart';

/// بث إشعار موجّه لكل المستخدمين أو العملاء فقط أو الأسر فقط.
/// يُحفظ في جدول broadcasts ← المشغل broadcasts_push يرسله لموضوع FCM المناسب
/// (all_users / all_customers / all_families) ← ويظهر أيضًا في مركز الإشعارات داخل التطبيق.
class BroadcastScreen extends StatefulWidget {
  const BroadcastScreen({super.key});

  @override
  State<BroadcastScreen> createState() => _BroadcastScreenState();
}

class _BroadcastScreenState extends State<BroadcastScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  var _audience = BroadcastAudience.allUsers;
  late Future<List<Json>> _history = Repos.admin.broadcastsHistory();

  Future<void> _send() async {
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      Toast.show(context, 'اكتب العنوان والنص', error: true);
      return;
    }
    if (!await confirmAction(context, title: 'إرسال إلى "${_audience.label}"؟', confirm: 'إرسال')) return;
    try {
      await Repos.admin.broadcast(_title.text.trim(), _body.text.trim(), _audience);
      _title.clear();
      _body.clear();
      setState(() => _history = Repos.admin.broadcastsHistory());
      if (mounted) Toast.show(context, 'تم الإرسال');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('إشعار جديد', style: context.text.titleMedium),
              const SizedBox(height: 12),
              SegmentedButton<BroadcastAudience>(
                segments: [for (final a in BroadcastAudience.values) ButtonSegment(value: a, label: Text(a.label))],
                selected: {_audience},
                onSelectionChanged: (s) => setState(() => _audience = s.first),
              ),
              const SizedBox(height: 12),
              TextField(controller: _title, maxLength: 50, decoration: const InputDecoration(labelText: 'العنوان', hintText: 'مثال: عروض رمضان بدأت')),
              TextField(controller: _body, maxLines: 3, maxLength: 160, decoration: const InputDecoration(labelText: 'النص')),
              const SizedBox(height: 8),
              // معاينة شكل الإشعار
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: context.line.withValues(alpha: .5), borderRadius: Radii.field),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const CircleAvatar(radius: 16, backgroundColor: AppColors.terracotta, child: Icon(Icons.notifications_rounded, size: 16, color: Colors.white)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: Listenable.merge([_title, _body]),
                      builder: (_, __) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_title.text.isEmpty ? 'العنوان' : _title.text, style: context.text.titleSmall),
                        Text(_body.text.isEmpty ? 'نص الإشعار يظهر هنا' : _body.text, style: context.text.bodySmall),
                      ]),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              BusyButton(label: 'إرسال الإشعار', icon: Icons.send_rounded, onPressed: _send),
            ]),
          ),
        ),
        const SizedBox(height: 20),
        Text('المرسلة سابقًا', style: context.text.titleMedium),
        const SizedBox(height: 8),
        FutureBuilder<List<Json>>(
          future: _history,
          builder: (_, s) => Column(children: [
            for (final b in s.data ?? const <Json>[])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.campaign_outlined, color: AppColors.indigo),
                title: Text(b['title'] ?? ''),
                subtitle: Text('${BroadcastAudience.from(b['audience']).label} • ${Fmt.ago(asDate(b['created_at'])!)}\n${b['body'] ?? ''}'),
                isThreeLine: true,
              ),
          ]),
        ),
      ]);
}
