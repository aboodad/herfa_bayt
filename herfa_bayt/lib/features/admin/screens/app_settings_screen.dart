import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/user_models.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';

/// إعدادات التطبيق للأدمن — تُطبق فورًا دون تحديث التطبيق:
///  1) التسجيل والمصادقة لكل دور: فتح/إغلاق التسجيل، طريقة الدخول (بدون مصادقة / بريد / OTP)،
///     التصفح كضيف، حد الطلبات المفتوحة للضيف، واعتماد الأسر يدويًا أو تلقائيًا
///  2) المحادثات: تفعيلها، إخفاء الأرقام والروابط قبل الطلب، اشتراط حساب موثق
///  3) الطلبات: مدة الإلغاء التلقائي للطلب الذي لم يُرسل لواتساب
///  4) الصفحات الثابتة: من نحن، الشروط، الخصوصية، الأسئلة الشائعة
/// الإعدادات مفروضة في الخادم أيضًا (handle_new_user، start_conversation، run_maintenance)
/// حتى لا يمكن تجاوزها من تطبيق معدّل. وكل تغيير يُسجل في سجل التدقيق.
/// مرتبط بـ: SettingsRepository، جدول app_settings.
class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  AuthSettings? _auth;
  ChatSettings? _chat;
  int _cancelHours = 24;
  late final _closedMsg = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = await Repos.settings.authSettings();
    final c = await Repos.settings.chatSettings();
    final h = await Repos.settings.autoCancelHours();
    if (!mounted) return;
    setState(() {
      _auth = a;
      _chat = c;
      _cancelHours = h;
      _closedMsg.text = a.closedMessage;
    });
  }

  Future<void> _save() async {
    try {
      await Repos.settings.saveAuthSettings(AuthSettings(customer: _auth!.customer, family: _auth!.family, closedMessage: _closedMsg.text.trim()));
      await Repos.settings.saveChatSettings(_chat!);
      await Repos.settings.saveAutoCancelHours(_cancelHours);
      if (!mounted) return;
      await Provider.of<SessionController>(context, listen: false).refresh();
      if (mounted) Toast.show(context, 'تم حفظ الإعدادات وتطبيقها فورًا');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_auth == null) return const AppLoader();
    final c = _auth!.customer;
    final f = _auth!.family;
    return Scaffold(
      bottomNavigationBar: SafeArea(
        child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: BusyButton(label: 'حفظ الإعدادات', icon: Icons.save_outlined, onPressed: _save)),
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        // ================= العميل =================
        _Panel(
          icon: Icons.shopping_bag_outlined,
          color: AppColors.terracotta,
          title: 'تسجيل العملاء',
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('التسجيل مفتوح للعملاء'),
              value: c.registrationOpen,
              onChanged: (v) => setState(() => _auth = _copy(customer: c.copyWith(registrationOpen: v))),
            ),
            const SizedBox(height: 4),
            Text('طريقة الدخول', style: context.text.titleSmall),
            for (final m in AuthMethod.values)
              RadioListTile<AuthMethod>(
                contentPadding: EdgeInsets.zero,
                value: m,
                groupValue: c.method,
                title: Text(m.label),
                subtitle: Text(switch (m) {
                  AuthMethod.none => 'أسرع تجربة: حساب ضيف يُطلب منه الاسم والرقم عند الطلب فقط',
                  AuthMethod.email => 'لا يحتاج مزود رسائل SMS',
                  AuthMethod.phone => 'يتطلب تفعيل مزود SMS في Supabase (تكلفة لكل رسالة)',
                }),
                onChanged: (v) => setState(() => _auth = _copy(customer: c.copyWith(method: v))),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('السماح بالتصفح كضيف دون حساب'),
              value: c.guestBrowsing,
              onChanged: (v) => setState(() => _auth = _copy(customer: c.copyWith(guestBrowsing: v))),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('حد الطلبات المفتوحة للحساب غير الموثق'),
              trailing: QuantityStepper(
                value: c.maxOpenOrdersUnverified,
                min: 1,
                max: 20,
                onChanged: (v) => setState(() => _auth = _copy(customer: c.copyWith(maxOpenOrdersUnverified: v < 1 ? 1 : v))),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // ================= الأسرة =================
        _Panel(
          icon: Icons.storefront_outlined,
          color: AppColors.indigo,
          title: 'تسجيل الأسر المنتجة',
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('التسجيل مفتوح للأسر'),
              value: f.registrationOpen,
              onChanged: (v) => setState(() => _auth = _copy(family: f.copyWith(registrationOpen: v))),
            ),
            Text('طريقة الدخول', style: context.text.titleSmall),
            for (final m in [AuthMethod.email, AuthMethod.phone])
              RadioListTile<AuthMethod>(
                contentPadding: EdgeInsets.zero,
                value: m,
                groupValue: f.method == AuthMethod.none ? AuthMethod.email : f.method,
                title: Text(m.label),
                onChanged: (v) => setState(() => _auth = _copy(family: f.copyWith(method: v))),
              ),
            Text('لا يتوفر "بدون مصادقة" للأسر لأن رقم الواتساب هو قناة استقبال الطلبات.', style: context.text.bodySmall),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تتطلب الأسر الجديدة اعتماد الإدارة'),
              subtitle: const Text('عند الإيقاف تُفعّل المتاجر تلقائيًا بعد التسجيل'),
              value: f.requireAdminApproval,
              onChanged: (v) => setState(() => _auth = _copy(family: f.copyWith(requireAdminApproval: v))),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _Panel(
          icon: Icons.block_outlined,
          color: AppColors.inkMuted,
          title: 'رسالة إغلاق التسجيل',
          children: [TextField(controller: _closedMsg, maxLines: 2, decoration: const InputDecoration(hintText: 'تظهر لمن يحاول التسجيل أثناء الإغلاق'))],
        ),
        const SizedBox(height: 16),
        // ================= المحادثات =================
        _Panel(
          icon: Icons.chat_bubble_outline_rounded,
          color: AppColors.clay,
          title: 'المحادثات',
          children: [
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('تفعيل المحادثات داخل التطبيق'), value: _chat!.enabled, onChanged: (v) => setState(() => _chat = _chat!.copyWith(enabled: v))),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('إخفاء الأرقام والروابط قبل وجود طلب'),
              subtitle: const Text('يمنع سحب العملاء خارج المنصة'),
              value: _chat!.filterContactsBeforeOrder,
              onChanged: (v) => setState(() => _chat = _chat!.copyWith(filter: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('المحادثة للحسابات الموثقة فقط'),
              value: _chat!.requireVerifiedCustomer,
              onChanged: (v) => setState(() => _chat = _chat!.copyWith(verified: v)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // ================= الطلبات =================
        _Panel(
          icon: Icons.timer_outlined,
          color: AppColors.warning,
          title: 'الطلبات',
          children: [
            Text('إلغاء تلقائي للطلب الجديد الذي لم يُرسل عبر واتساب بعد: $_cancelHours ساعة', style: context.text.bodyMedium),
            Slider(value: _cancelHours.toDouble(), min: 1, max: 72, divisions: 71, label: '$_cancelHours', onChanged: (v) => setState(() => _cancelHours = v.round())),
          ],
        ),
        const SizedBox(height: 16),
        // ================= الصفحات =================
        _Panel(
          icon: Icons.article_outlined,
          color: AppColors.sage,
          title: 'الصفحات الثابتة',
          children: [
            for (final p in const [('about', 'من نحن'), ('terms', 'الشروط والأحكام'), ('privacy', 'سياسة الخصوصية'), ('faq', 'الأسئلة الشائعة')])
              ListTile(contentPadding: EdgeInsets.zero, title: Text(p.$2), trailing: const Icon(Icons.edit_outlined), onTap: () => _editPage(p.$1, p.$2)),
          ],
        ),
        const SizedBox(height: 24),
      ]),
    );
  }

  AuthSettings _copy({RoleAuthSettings? customer, RoleAuthSettings? family}) =>
      AuthSettings(customer: customer ?? _auth!.customer, family: family ?? _auth!.family, closedMessage: _closedMsg.text);

  Future<void> _editPage(String slug, String title) async {
    final page = await Repos.settings.page(slug);
    if (!mounted) return;
    final ctrl = TextEditingController(text: page?.content);
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: ctx.text.titleLarge),
          const SizedBox(height: 12),
          TextField(controller: ctrl, maxLines: 12, minLines: 6),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ الصفحة')),
        ]),
      ),
    );
    if (ok != true) return;
    try {
      await Repos.settings.savePage(slug, title, ctrl.text);
      if (mounted) Toast.show(context, 'تم حفظ الصفحة');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.icon, required this.color, required this.title, required this.children});
  final IconData icon;
  final Color color;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: Radii.field),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Text(title, style: context.text.titleMedium),
            ]),
            const SizedBox(height: 8),
            ...children,
          ]),
        ),
      );
}
