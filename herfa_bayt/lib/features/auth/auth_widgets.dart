import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/herfa_motifs.dart';

/// إطار موحد لشاشات المصادقة: نقش خفيف + شعار + عنوان كبير + المحتوى.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.title, this.subtitle, required this.children, this.showBack = false});
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final bool showBack;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: showBack ? AppBar() : null,
        body: Stack(children: [
          const Positioned(top: 0, left: 0, right: 0, height: 220, child: Opacity(opacity: .45, child: LatticeBackground())),
          SafeArea(
            child: ListView(
              padding: Insets.screen.copyWith(top: showBack ? 0 : 28, bottom: 32),
              children: [
                if (!showBack) const Align(alignment: AlignmentDirectional.centerStart, child: HerfaLogo(size: 26)),
                const SizedBox(height: 36),
                Text(title, style: context.text.headlineMedium),
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(subtitle!, style: context.text.bodyMedium?.copyWith(color: context.muted)),
                ],
                const SizedBox(height: 28),
                ...children,
              ],
            ),
          ),
        ]),
      );
}

/// التحقق من المدخلات
class Validators {
  Validators._();
  static String? required(String? v, [String label = 'هذا الحقل']) => (v == null || v.trim().isEmpty) ? '$label مطلوب' : null;
  static String? email(String? v) =>
      (v == null || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim())) ? 'أدخل بريدًا صحيحًا' : null;
  static String? password(String? v) => (v == null || v.length < 6) ? '٦ أحرف على الأقل' : null;

  /// رقم جوال دولي مثل +967771234567
  static String? phone(String? v) {
    final d = (v ?? '').replaceAll(RegExp(r'[\s\-]'), '');
    return RegExp(r'^\+?\d{9,15}$').hasMatch(d) ? null : 'أدخل رقمًا صحيحًا مع رمز الدولة';
  }

  /// يضيف +967 إن أدخل المستخدم الرقم المحلي فقط
  static String normalizePhone(String v) {
    var p = v.replaceAll(RegExp(r'[\s\-]'), '');
    if (p.startsWith('00')) p = '+${p.substring(2)}';
    if (!p.startsWith('+')) p = p.startsWith('967') ? '+$p' : '+967$p';
    return p;
  }
}
