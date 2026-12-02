import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/enums.dart';
import '../../data/repositories/repos.dart';
import '../../state/session_controller.dart';
import 'auth_widgets.dart';
import 'otp_screen.dart';

/// إنشاء حساب جديد (عميل أو أسرة).
///
/// شكل النموذج يتغير حسب ما اختاره الأدمن في "إعدادات التسجيل":
///  - التسجيل مغلق ← رسالة الإغلاق فقط
///  - email ← اسم + جوال + بريد + كلمة مرور
///  - phone ← اسم + جوال ← رمز OTP
///  - none (للعميل فقط) ← اسم + جوال، ويُنشأ حساب ضيف بدون تحقق
/// مرتبط بـ: AuthRepository، handle_new_user في قاعدة البيانات، شاشة إعدادات التسجيل للأدمن.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.role});
  final UserRole role;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _agree = false;

  bool get _isFamily => widget.role == UserRole.family;

  Future<void> _submit(AuthMethod method) async {
    if (!_form.currentState!.validate()) return;
    if (!_agree) {
      Toast.show(context, 'وافق على الشروط والأحكام أولًا', error: true);
      return;
    }
    final phone = Validators.normalizePhone(_phone.text);
    try {
      switch (method) {
        case AuthMethod.email:
          final res = await Repos.auth.signUpWithEmail(
              email: _email.text, password: _password.text, fullName: _name.text, phone: phone, role: widget.role);
          // إذا كان "تأكيد البريد" مفعّلًا في Supabase لا تُنشأ جلسة حتى يضغط المستخدم رابط التأكيد
          if (res.session == null && mounted) {
            Toast.show(context, 'تم إنشاء الحساب. أكّد بريدك من الرسالة المرسلة ثم سجّل الدخول');
            context.pop();
          }
        case AuthMethod.phone:
          await Repos.auth.sendPhoneOtp(phone, fullName: _name.text, role: widget.role);
          if (mounted) context.push('/otp', extra: OtpArgs(phone: phone));
        case AuthMethod.none:
          await Repos.auth.signInAsGuest();
          await Repos.auth.updateMyProfile(fullName: _name.text, phone: phone);
          if (mounted) await Provider.of<SessionController>(context, listen: false).refresh();
      }
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final s = session.authSettings.forRole(widget.role);
    // الأسرة لا تسجل بدون مصادقة لأن رقم الواتساب قناة الطلبات
    final method = (_isFamily && s.method == AuthMethod.none) ? AuthMethod.email : s.method;

    if (!s.registrationOpen) {
      return AuthScaffold(
        showBack: true,
        title: 'التسجيل متوقف',
        subtitle: session.authSettings.closedMessage,
        children: [OutlinedButton(onPressed: () => context.pop(), child: const Text('رجوع'))],
      );
    }

    return AuthScaffold(
      showBack: true,
      title: _isFamily ? 'سجّل متجرك' : 'حساب جديد',
      subtitle: _isFamily
          ? 'بعد إنشاء الحساب ستكمل بيانات المتجر، ثم تراجعها الإدارة قبل ظهورها للعملاء'
          : 'اطلب من الأسر المنتجة وتابع طلباتك في مكان واحد',
      children: [
        Form(
          key: _form,
          child: Column(children: [
            TextFormField(
              controller: _name,
              decoration: InputDecoration(labelText: _isFamily ? 'اسم صاحبة/صاحب المتجر' : 'الاسم', prefixIcon: const Icon(Icons.person_outline_rounded)),
              validator: (v) => Validators.required(v, 'الاسم'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: _isFamily ? 'رقم الجوال (واتساب)' : 'رقم الجوال',
                hintText: '7XXXXXXXX',
                prefixIcon: const Icon(Icons.phone_outlined),
                helperText: method == AuthMethod.phone ? 'سيصلك رمز تحقق برسالة نصية' : null,
              ),
              validator: Validators.phone,
            ),
            if (method == AuthMethod.email) ...[
              const SizedBox(height: 14),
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
                obscureText: true,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'كلمة المرور', prefixIcon: Icon(Icons.lock_outline_rounded)),
                validator: Validators.password,
              ),
            ],
          ]),
        ),
        const SizedBox(height: 10),
        CheckboxListTile(
          value: _agree,
          onChanged: (v) => setState(() => _agree = v ?? false),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text.rich(TextSpan(text: 'أوافق على ', style: context.text.bodyMedium, children: [
            WidgetSpan(
              child: GestureDetector(
                onTap: () => context.push('/page/terms'),
                child: Text('الشروط والأحكام', style: context.text.bodyMedium?.copyWith(decoration: TextDecoration.underline)),
              ),
            ),
            const TextSpan(text: ' وسياسة الخصوصية'),
          ])),
        ),
        const SizedBox(height: 12),
        BusyButton(
          label: switch (method) {
            AuthMethod.phone => 'إرسال رمز التحقق',
            AuthMethod.none => 'متابعة',
            AuthMethod.email => 'إنشاء الحساب',
          },
          onPressed: () => _submit(method),
        ),
        if (method == AuthMethod.none) ...[
          const SizedBox(height: 10),
          Text('يمكنك توثيق حسابك لاحقًا من الإعدادات لفتح المحادثات والتقييمات.', style: context.text.bodySmall, textAlign: TextAlign.center),
        ],
      ],
    );
  }
}
