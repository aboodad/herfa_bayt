import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/herfa_motifs.dart';
import '../../core/widgets/pottery_3d.dart';
import '../../state/session_controller.dart';

/// شاشة البداية: المبخرة ثلاثية الأبعاد تدور بينما تُحمّل الجلسة والإعدادات.
/// بعد انتهاء SessionController.init() يوجّه الموجّه المستخدم تلقائيًا.
/// مرتبط بـ: SessionController.init، app_router (redirect).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    // انتظار بسيط ليرى المستخدم الحركة، بالتوازي مع التحميل الفعلي
    final session = Provider.of<SessionController>(context, listen: false);
    Future.wait([session.init(), Future.delayed(const Duration(milliseconds: 1600))]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(children: [
        const Positioned.fill(child: Opacity(opacity: .5, child: LatticeBackground())),
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Pottery3D(size: 190).animate().fadeIn(duration: 700.ms).scaleXY(begin: .9, curve: Curves.easeOutBack),
            const SizedBox(height: 18),
            Text('حِرفة وبيت', style: context.text.displaySmall)
                .animate()
                .fadeIn(delay: 300.ms, duration: 600.ms)
                .slideY(begin: .3, curve: Curves.easeOutCubic),
            const SizedBox(height: 6),
            Text('من بيوت الأسر المنتجة إلى بيتك', style: context.text.bodyMedium?.copyWith(color: context.muted))
                .animate()
                .fadeIn(delay: 600.ms, duration: 600.ms),
          ]),
        ),
        const Positioned(left: 0, right: 0, bottom: 0, child: SaduBand(height: 22, color: AppColors.terracotta)),
      ]),
    );
  }
}
