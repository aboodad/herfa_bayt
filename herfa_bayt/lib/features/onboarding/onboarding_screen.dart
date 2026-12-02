import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/herfa_motifs.dart';
import '../../core/widgets/pottery_3d.dart';
import '../../state/session_controller.dart';

/// شاشات الترحيب (تظهر مرة واحدة فقط): ثلاث صفحات تشرح فكرة المنصة.
/// مرتبط بـ: SessionController.markOnboardingSeen ← ثم شاشة الدخول.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _index = 0;

  static const _slides = [
    (no: '٠١', title: 'صُنع في البيت', body: 'مأكولات وحلويات وبخور وتطريز من أسر منتجة موثقة في مدينتك.', color: AppColors.terracotta),
    (no: '٠٢', title: 'كل منتج مُراجَع', body: 'لا يظهر أي منتج إلا بعد مراجعة الإدارة للصور والسعر والوصف.', color: AppColors.indigo),
    (no: '٠٣', title: 'اطلب ووثّق', body: 'طلبك يُحفظ برقم مرجعي، ثم تتفق مع الأسرة على الدفع عبر واتساب.', color: AppColors.clay),
  ];

  Future<void> _finish() async {
    await Provider.of<SessionController>(context, listen: false).markOnboardingSeen();
    if (mounted) context.go('/login');
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: Insets.screen.copyWith(top: 8),
            child: Row(children: [
              const HerfaLogo(size: 24),
              const Spacer(),
              TextButton(onPressed: _finish, child: const Text('تخطي')),
            ]),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) {
                final s = _slides[i];
                return Padding(
                  padding: Insets.screen,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Center(child: Pottery3D(size: 200, color: s.color, smoke: i == 0)),
                    const SizedBox(height: 28),
                    Text(s.no, style: context.text.titleMedium?.copyWith(color: s.color)),
                    const SizedBox(height: 4),
                    Text(s.title, style: context.text.displaySmall).animate(key: ValueKey(i)).fadeIn(duration: 450.ms).slideX(begin: -.08),
                    const SizedBox(height: 10),
                    Text(s.body, style: context.text.bodyLarge?.copyWith(color: context.muted))
                        .animate(key: ValueKey('b$i'))
                        .fadeIn(delay: 120.ms, duration: 450.ms),
                  ]),
                );
              },
            ),
          ),
          Padding(
            padding: Insets.screen.copyWith(bottom: 20),
            child: Row(children: [
              // مؤشر الصفحات: خطوط بدل النقاط
              for (var i = 0; i < _slides.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsetsDirectional.only(end: 6),
                  width: i == _index ? 28 : 10,
                  height: 4,
                  decoration: BoxDecoration(color: i == _index ? AppColors.terracotta : context.line, borderRadius: Radii.pill),
                ),
              const Spacer(),
              SizedBox(
                width: 150,
                child: FilledButton(
                  onPressed: last ? _finish : () => _pages.nextPage(duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic),
                  child: Text(last ? 'ابدأ الآن' : 'التالي'),
                ),
              ),
            ]),
          ),
          const SaduBand(height: 14, opacity: .8),
        ]),
      ),
    );
  }
}
