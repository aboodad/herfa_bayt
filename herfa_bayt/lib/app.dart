import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/router/app_router.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'data/models/enums.dart';
import 'state/favorites_controller.dart';
import 'state/session_controller.dart';
import 'state/theme_controller.dart';

/// جذر التطبيق: الثيم، اللغة العربية واتجاه RTL، والموجّه.
///
/// يراقب الجلسة: عند دخول مستخدم جديد يسجل جهازه للإشعارات ويحمّل مفضلته.
class HerfaApp extends StatefulWidget {
  const HerfaApp({super.key});

  @override
  State<HerfaApp> createState() => _HerfaAppState();
}

class _HerfaAppState extends State<HerfaApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final SessionController _session = Provider.of<SessionController>(context, listen: false);
  late final GoRouter _router = AppRouter.create(_session);
  String? _lastUserId;

  @override
  void initState() {
    super.initState();
    NotificationService.attach(_router, _messenger);
    _session.addListener(_onSessionChanged);
  }

  /// عند تغيّر المستخدم: تسجيل الجهاز للإشعارات وتحميل المفضلة
  void _onSessionChanged() {
    final uid = _session.userId;
    if (uid == _lastUserId) return;
    _lastUserId = uid;
    final favs = Provider.of<FavoritesController>(context, listen: false);
    if (uid == null) {
      favs.clear();
      return;
    }
    NotificationService.registerForUser(_session.role ?? UserRole.customer);
    if (_session.role == UserRole.customer && !_session.isGuest) favs.load();
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<ThemeController>().mode;
    return MaterialApp.router(
      title: 'حِرفة وبيت',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messenger,
      routerConfig: _router,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: mode,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
