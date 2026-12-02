import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/common.dart';
import '../../data/models/enums.dart';
import '../../data/repositories/repos.dart';
import '../../state/session_controller.dart';
import 'auth_widgets.dart';
import 'otp_screen.dart';

/// توثيق حساب الضيف (ترقية الحساب المجهول) دون فقدان طلباته أو سلته.
/// بالبريد: updateUser(email, password). بالجوال: updateUser(phone) ثم رمز OTP.
/// مرتبط بـ: الإعدادات، رسائل "وثّق حسابك" في المحادثة والتقييم والمفضلة.
class UpgradeAccountScreen extends StatefulWidget {
  const UpgradeAccountScreen({super.key});

  @override
  State<UpgradeAccountScreen> createState() => _UpgradeAccountScreenState();
}

class _UpgradeAccountScreenState extends State<UpgradeAccountScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();

  Future<void> _submit(bool byPhone) async {
    if (!_form.currentState!.validate()) return;
    try {
      if (byPhone) {
        final phone = Validators.normalizePhone(_phone.text);
        await Repos.auth.upgradeGuestWithPhone(phone);
        if (mounted) context.push('/otp', extra: OtpArgs(phone: phone, isUpgrade: true));
      } else {
        await Repos.auth.upgradeGuestWithEmail(_email.text, _password.text);
        if (!mounted) return;
        await Provider.of<SessionController>(context, listen: false).refresh();
        if (mounted) {
          Toast.show(context, 'تم ربط البريد. قد يصلك رابط تأكيد على بريدك');
          context.pop();
        }
      }
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final byPhone = context.watch<SessionController>().authSettings.customer.method == AuthMethod.phone;
    return AuthScaffold(
      showBack: true,
      title: 'وثّق حسابك',
      subtitle: 'تبقى طلباتك وسلتك كما هي، وتُفتح لك المحادثات والتقييمات والمفضلة.',
      children: [
        Form(
          key: _form,
          child: Column(children: [
            if (byPhone)
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'رقم الجوال', prefixIcon: Icon(Icons.phone_outlined)),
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
                obscureText: true,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'كلمة المرور', prefixIcon: Icon(Icons.lock_outline_rounded)),
                validator: Validators.password,
              ),
            ],
          ]),
        ),
        const SizedBox(height: 20),
        BusyButton(label: byPhone ? 'إرسال رمز التحقق' : 'توثيق الحساب', onPressed: () => _submit(byPhone)),
      ],
    );
  }
}
