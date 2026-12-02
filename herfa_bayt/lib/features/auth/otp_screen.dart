import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/repos.dart';
import '../../state/session_controller.dart';
import 'auth_widgets.dart';

/// بيانات تُمرر لشاشة الرمز
class OtpArgs {
  const OtpArgs({required this.phone, this.isUpgrade = false});
  final String phone;
  final bool isUpgrade; // ترقية حساب ضيف (phoneChange) بدل الدخول العادي
}

/// إدخال رمز التحقق المرسل برسالة نصية (6 أرقام) مع إعادة الإرسال بعد 60 ثانية.
/// مرتبط بـ: AuthRepository.verifyPhoneOtp / verifyPhoneChange.
class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.args});
  final OtpArgs args;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _code = TextEditingController();
  int _seconds = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _seconds = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _seconds--);
      if (_seconds <= 0) t.cancel();
    });
  }

  Future<void> _verify() async {
    if (_code.text.trim().length < 6) return;
    try {
      if (widget.args.isUpgrade) {
        await Repos.auth.verifyPhoneChange(widget.args.phone, _code.text);
        if (mounted) {
          await Provider.of<SessionController>(context, listen: false).refresh();
          if (mounted) {
            Toast.show(context, 'تم توثيق حسابك');
            Navigator.of(context)
              ..pop()
              ..pop();
          }
        }
      } else {
        await Repos.auth.verifyPhoneOtp(widget.args.phone, _code.text);
      }
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  Future<void> _resend() async {
    try {
      widget.args.isUpgrade ? await Repos.auth.upgradeGuestWithPhone(widget.args.phone) : await Repos.auth.sendPhoneOtp(widget.args.phone);
      _startTimer();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
        showBack: true,
        title: 'رمز التحقق',
        subtitle: 'أدخل الرمز المرسل إلى ${widget.args.phone}',
        children: [
          TextField(
            controller: _code,
            autofocus: true,
            maxLength: 6,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: context.text.headlineMedium?.copyWith(letterSpacing: 14),
            decoration: const InputDecoration(counterText: '', hintText: '••••••'),
            onChanged: (v) => v.length == 6 ? _verify() : null,
          ),
          const SizedBox(height: 20),
          BusyButton(label: 'تحقق', onPressed: _verify),
          const SizedBox(height: 12),
          Center(
            child: _seconds > 0
                ? Text('إعادة الإرسال بعد $_seconds ث', style: context.text.bodySmall)
                : TextButton(onPressed: _resend, child: const Text('إعادة إرسال الرمز')),
          ),
        ],
      );
}
