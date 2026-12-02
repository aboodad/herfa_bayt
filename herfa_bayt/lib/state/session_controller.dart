import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/services/notification_service.dart';
import '../data/models/catalog_models.dart';
import '../data/models/enums.dart';
import '../data/models/user_models.dart';
import '../data/repositories/repos.dart';

/// حالة الجلسة: من المستخدم الحالي؟ ما دوره؟ هل لديه متجر؟
///
/// يستمع لتغيّرات Supabase Auth ويعيد تحميل الملف الشخصي تلقائيًا،
/// ويُبلغ الموجّه (GoRouter) ليعيد توجيه المستخدم لواجهته الصحيحة حسب الدور:
///   عميل ← /customer ، أسرة ← /family (أو إعداد المتجر/الانتظار) ، أدمن ← /admin
/// مرتبط بـ: app_router.dart (redirect)، وكل شاشة تحتاج بيانات المستخدم.
class SessionController extends ChangeNotifier {
  bool initialized = false;
  bool onboardingSeen = false;
  Profile? profile;
  Family? myFamily;
  AuthSettings authSettings = const AuthSettings();
  ChatSettings chatSettings = const ChatSettings();
  List<City> cities = const [];
  StreamSubscription<AuthState>? _authSub;

  bool get isLoggedIn => Supabase.instance.client.auth.currentSession != null && profile != null;
  bool get isGuest => profile?.isAnonymous ?? false;
  UserRole? get role => profile?.role;
  String? get userId => profile?.id;

  /// تُستدعى مرة واحدة من شاشة البداية
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    onboardingSeen = prefs.getBool('onboarding_seen') ?? false;
    await _loadPublicSettings();
    await _loadUser();
    _authSub = Repos.auth.onAuthChange.listen((event) async {
      if (event.event == AuthChangeEvent.signedIn ||
          event.event == AuthChangeEvent.signedOut ||
          event.event == AuthChangeEvent.userUpdated) {
        await _loadUser();
        notifyListeners();
      }
    });
    initialized = true;
    notifyListeners();
  }

  Future<void> _loadPublicSettings() async {
    try {
      authSettings = await Repos.settings.authSettings();
      chatSettings = await Repos.settings.chatSettings();
      cities = await Repos.settings.cities();
    } catch (_) {
      // بدون اتصال: نستخدم القيم الافتراضية
    }
  }

  Future<void> _loadUser() async {
    try {
      profile = await Repos.auth.fetchMyProfile();
      myFamily = profile?.role == UserRole.family ? await Repos.family.myFamily() : null;
      // حساب موقوف: خروج فوري
      if (profile?.isSuspended ?? false) {
        await Repos.auth.signOut();
        profile = null;
        myFamily = null;
      }
    } catch (_) {
      profile = null;
      myFamily = null;
    }
  }

  /// إعادة تحميل بعد تعديل الملف أو إنشاء المتجر
  Future<void> refresh() async {
    await _loadPublicSettings();
    await _loadUser();
    notifyListeners();
  }

  Future<void> markOnboardingSeen() async {
    onboardingSeen = true;
    (await SharedPreferences.getInstance()).setBool('onboarding_seen', true);
    notifyListeners();
  }

  Future<void> signOut() async {
    await NotificationService.unregister();
    await Repos.auth.signOut();
    profile = null;
    myFamily = null;
    notifyListeners();
  }

  String cityName(int? id) => cities.where((c) => c.id == id).map((c) => c.name).firstOrNull ?? '';

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
