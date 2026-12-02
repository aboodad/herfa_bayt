import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/enums.dart';
import '../../data/repositories/repos.dart';
import '../../state/session_controller.dart';
import 'auth_widgets.dart';
import 'otp_screen.dart';

/// شاشة الدخول.
/// تعرض الدخول بالبريد، وبرقم الجوال إذا فعّله الأدمن لأي دور،
/// وزر "تصفح كضيف" إذا كان التصفح بدون حساب مسموحًا.
/// مرتبط بـ: AuthRepository، إعدادات التسجيل (app_settings.auth)، شاشة التسجيل وOTP.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  bool _usePhone = false;
  bool _obscure = true;

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    try {
      if (_usePhone) {
        final phone = Validators.normalizePhone(_phone.text);
        await Repos.auth.sendPhoneOtp(phone);
        if (mounted) context.push('/otp', extra: OtpArgs(phone: phone));
      } else {
        await Repos.auth.signInWithEmail(_email.text, _password.text);
        // الموجّه سيحوّل المستخدم تلقائيًا بعد تحديث الجلسة
      }
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  Future<void> _guest() async {
    try {
      await Repos.auth.signInAsGuest();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  Future<void> _forgot() async {
    if (Validators.email(_email.text) != null) {
      Toast.show(context, 'اكتب بريدك أولًا ثم اضغط "نسيت كلمة المرور"', error: true);
      return;
    }
    try {
      await Repos.auth.sendPasswordReset(_email.text);
      if (mounted) Toast.show(context, 'أرسلنا رابط إعادة التعيين إلى بريدك');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SessionController>().authSettings;
    final phoneEnabled = settings.customer.method == AuthMethod.phone || settings.family.method == AuthMethod.phone;
    final guestAllowed = settings.customer.guestBrowsing || settings.customer.method == AuthMethod.none;

    return AuthScaffold(
      title: 'أهلًا بعودتك',
      subtitle: 'سجّل دخولك لمتابعة طلباتك أو متجرك',
      children: [
        if (phoneEnabled) ...[
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('البريد'), icon: Icon(Icons.mail_outline_rounded)),
              ButtonSegment(value: true, label: Text('الجوال'), icon: Icon(Icons.phone_iphone_rounded)),
            ],
            selected: {_usePhone},
            onSelectionChanged: (v) => setState(() => _usePhone = v.first),
          ),
          const SizedBox(height: 20),
        ],
        Form(
          key: _form,
          child: Column(children: [
            if (_usePhone)
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'رقم الجوال', hintText: '+9677XXXXXXXX', prefixIcon: Icon(Icons.phone_outlined)),
                validator: Validators.phone,
              )
            else ...[
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'البريد الإلكتروني', prefixIcon: Icon(Icons.mail_outline_rounded)),
                validator: Validators.email,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: 'كلمة المرور',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: Validators.password,
              ),
              Align(alignment: AlignmentDirectional.centerEnd, child: TextButton(onPressed: _forgot, child: const Text('نسيت كلمة المرور؟'))),
            ],
          ]),
        ),
        const SizedBox(height: 12),
        BusyButton(label: _usePhone ? 'إرسال رمز التحقق' : 'دخول', onPressed: _login),
        if (guestAllowed) ...[
          const SizedBox(height: 12),
          BusyButton(label: 'تصفح كضيف', outlined: true, icon: Icons.storefront_outlined, onPressed: _guest),
        ],
        const SizedBox(height: 32),
        Row(children: [
          Expanded(child: Divider(color: context.line)),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('حساب جديد', style: context.text.bodySmall)),
          Expanded(child: Divider(color: context.line)),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: _RoleTile(
              icon: Icons.shopping_bag_outlined,
              title: 'أنا عميل',
              subtitle: 'أتسوق من الأسر',
              color: AppColors.terracotta,
              onTap: () => context.push('/register?role=customer'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _RoleTile(
              icon: Icons.storefront_outlined,
              title: 'أنا أسرة منتجة',
              subtitle: 'أعرض منتجاتي',
              color: AppColors.indigo,
              onTap: () => context.push('/register?role=family'),
            ),
          ),
        ]),
        const SizedBox(height: 24),
        Center(
          child: TextButton(
            onPressed: () => context.push('/page/terms'),
            child: Text('الشروط والأحكام', style: context.text.bodySmall),
          ),
        ),
      ],
    );
  }
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({required this.icon, required this.title, required this.subtitle, required this.color, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color.withValues(alpha: .08),
        shape: RoundedRectangleBorder(borderRadius: Radii.card, side: BorderSide(color: color.withValues(alpha: .25))),
        child: InkWell(
          borderRadius: Radii.card,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: color),
              const SizedBox(height: 10),
              Text(title, style: context.text.titleSmall),
              Text(subtitle, style: context.text.bodySmall),
            ]),
          ),
        ),
      );
}
