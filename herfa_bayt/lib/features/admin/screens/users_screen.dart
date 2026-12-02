import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/user_models.dart';
import '../../../data/repositories/repos.dart';

/// إدارة المستخدمين: بحث بالاسم أو الجوال، فلتر بالدور، وإيقاف/تفعيل الحساب مع السبب.
/// إيقاف حساب أسرة يوقف متجرها أيضًا (الدالة set_user_status)، ويُسجل القرار في سجل التدقيق.
class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  UserRole? _role;
  String _search = '';
  Timer? _debounce;
  late Future<List<Profile>> _future = Repos.admin.users();
  void _reload() => setState(() => _future = Repos.admin.users(search: _search, role: _role));

  Future<void> _toggle(Profile p) async {
    final suspend = !p.isSuspended;
    String? reason;
    if (suspend) {
      reason = await askReason(context, title: 'سبب إيقاف ${p.displayName}', quick: const ['مخالفة سياسات المنصة', 'بلاغات متكررة', 'احتيال']);
      if (reason == null) return;
    }
    try {
      await Repos.admin.setUserSuspended(p.id, suspend, reason: reason);
      _reload();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: TextField(
            decoration: const InputDecoration(hintText: 'ابحث بالاسم أو رقم الجوال', prefixIcon: Icon(Icons.search_rounded), isDense: true),
            onChanged: (v) {
              _search = v;
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), _reload);
            },
          ),
        ),
        SizedBox(
          height: 56,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            scrollDirection: Axis.horizontal,
            children: [
              for (final r in [null, ...UserRole.values])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(r?.label ?? 'الكل'),
                    selected: _role == r,
                    onSelected: (_) {
                      _role = r;
                      _reload();
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: AsyncView<List<Profile>>(
            future: _future,
            onRetry: _reload,
            isEmpty: (l) => l.isEmpty,
            empty: const EmptyState(icon: Icons.person_search_outlined, title: 'لا يوجد مستخدمون مطابقون'),
            builder: (list) => ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              itemCount: list.length,
              separatorBuilder: (_, __) => Divider(color: context.line, indent: 70),
              itemBuilder: (_, i) {
                final p = list[i];
                return ListTile(
                  leading: AppAvatar(url: p.avatarUrl, name: p.displayName),
                  title: Text(p.displayName, style: context.text.titleSmall),
                  subtitle: Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(p.phone ?? '—', textDirection: TextDirection.ltr, style: context.text.bodySmall),
                    StatusPill(label: p.role.label, color: p.role == UserRole.admin ? AppColors.indigo : (p.role == UserRole.family ? AppColors.clay : AppColors.sage), dense: true),
                    if (p.isAnonymous) const StatusPill(label: 'ضيف', color: AppColors.warning, dense: true),
                    if (p.isSuspended) const StatusPill(label: 'موقوف', color: AppColors.error, dense: true),
                  ]),
                  trailing: p.role == UserRole.admin
                      ? null
                      : TextButton(
                          style: TextButton.styleFrom(foregroundColor: p.isSuspended ? AppColors.success : AppColors.error),
                          onPressed: () => _toggle(p),
                          child: Text(p.isSuspended ? 'تفعيل' : 'إيقاف'),
                        ),
                );
              },
            ),
          ),
        ),
      ]);
}
