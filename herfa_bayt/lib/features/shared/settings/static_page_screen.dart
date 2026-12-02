import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/herfa_motifs.dart';
import '../../../data/repositories/repos.dart';

/// صفحة نصية ثابتة يديرها الأدمن (من نحن، الشروط، الخصوصية، الأسئلة الشائعة) من جدول app_pages.
class StaticPageScreen extends StatelessWidget {
  const StaticPageScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: Repos.settings.page(slug),
        builder: (context, snap) => Scaffold(
          appBar: AppBar(title: Text(snap.data?.title ?? '')),
          body: !snap.hasData && snap.connectionState != ConnectionState.done
              ? const AppLoader()
              : ListView(padding: Insets.screen.copyWith(top: 8, bottom: 32), children: [
                  const SaduBand(height: 10, opacity: .6),
                  const SizedBox(height: 20),
                  Text(snap.data?.content ?? 'لا يوجد محتوى', style: context.text.bodyLarge?.copyWith(height: 1.9)),
                ]),
        ),
      );
}
