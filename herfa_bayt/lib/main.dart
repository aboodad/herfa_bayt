import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/services/notification_service.dart';
import 'state/cart_controller.dart';
import 'state/favorites_controller.dart';
import 'state/session_controller.dart';
import 'state/theme_controller.dart';

/// نقطة بداية التطبيق.
/// الترتيب: تهيئة Flutter ← بيانات التاريخ العربية ← Supabase ← Firebase ← الحالة العامة ← تشغيل الواجهة.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);

  await initializeDateFormatting('ar');
  await Supabase.initialize(url: AppConfig.supabaseUrl, anonKey: AppConfig.supabaseAnonKey);
  await NotificationService.initFirebase();

  final theme = ThemeController()..load();
  final cart = CartController()..load();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SessionController()), // تُهيأ في شاشة البداية
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider.value(value: cart),
        ChangeNotifierProvider(create: (_) => FavoritesController()),
      ],
      child: const HerfaApp(),
    ),
  );
}
