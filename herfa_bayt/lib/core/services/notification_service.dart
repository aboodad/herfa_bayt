import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/enums.dart';
import '../../data/repositories/repos.dart';

/// الإشعارات الفورية عبر Firebase Cloud Messaging.
///
/// المسار الكامل لإشعار مثل "طلب جديد":
///   1) التطبيق يستدعي place_order ← يُنشأ صف في orders
///   2) المشغل orders_notify ينشئ صفًا في notifications لصاحب المتجر
///   3) المشغل notifications_push يستدعي Edge Function: send-fcm-notification
///   4) الدالة تجلب توكنات أجهزة المستخدم من user_devices وترسل عبر FCM
///   5) هذا الملف يستقبل الإشعار ويعرضه، وعند الضغط عليه يفتح الشاشة المناسبة
///
/// إذا لم يُضف ملف google-services.json بعد، تفشل تهيئة Firebase بهدوء
/// ويبقى التطبيق يعمل، والإشعارات تظهر داخل التطبيق فقط (شاشة الإشعارات).
/// مرتبط بـ: main.dart (التهيئة)، SessionController (بعد الدخول)، شاشة الإشعارات.
class NotificationService {
  NotificationService._();
  static bool _ready = false;
  static GoRouter? _router;
  static GlobalKey<ScaffoldMessengerState>? _messenger;

  /// تهيئة Firebase (تُستدعى قبل runApp)
  static Future<void> initFirebase() async {
    try {
      await Firebase.initializeApp();
      _ready = true;
    } catch (e) {
      debugPrint('Firebase غير مهيأ بعد (أضف google-services.json): $e');
    }
  }

  /// ربط المستمعين بعد إنشاء الموجّه
  static void attach(GoRouter router, GlobalKey<ScaffoldMessengerState> messenger) {
    _router = router;
    _messenger = messenger;
    if (!_ready) return;

    // إشعار وصل والتطبيق مفتوح: نعرضه كشريط داخل التطبيق
    FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      if (n == null) return;
      _messenger?.currentState?.showSnackBar(SnackBar(
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(n.title ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
          if (n.body != null) Text(n.body!, maxLines: 2, overflow: TextOverflow.ellipsis),
        ]),
        action: SnackBarAction(label: 'عرض', onPressed: () => openFromData(m.data)),
      ));
    });
    // الضغط على إشعار والتطبيق في الخلفية
    FirebaseMessaging.onMessageOpenedApp.listen((m) => openFromData(m.data));
    // التطبيق كان مغلقًا وفُتح من إشعار
    FirebaseMessaging.instance.getInitialMessage().then((m) {
      if (m != null) openFromData(m.data);
    });
  }

  /// بعد تسجيل الدخول: طلب الإذن، حفظ التوكن، والاشتراك في مواضيع البث حسب الدور
  static Future<void> registerForUser(UserRole role) async {
    if (!_ready) return;
    try {
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission(alert: true, badge: true, sound: true);
      final token = await fm.getToken();
      if (token != null) await Repos.notifications.registerDevice(token, Platform.isIOS ? 'ios' : 'android');
      fm.onTokenRefresh.listen((t) => Repos.notifications.registerDevice(t, Platform.isIOS ? 'ios' : 'android'));

      await fm.subscribeToTopic('all_users');
      if (role == UserRole.customer) {
        await fm.subscribeToTopic('all_customers');
        await fm.unsubscribeFromTopic('all_families');
      } else if (role == UserRole.family) {
        await fm.subscribeToTopic('all_families');
        await fm.unsubscribeFromTopic('all_customers');
      }
    } catch (e) {
      debugPrint('تعذر تسجيل الجهاز للإشعارات: $e');
    }
  }

  /// عند الخروج: حذف توكن هذا الجهاز حتى لا تصل إشعارات الحساب السابق
  static Future<void> unregister() async {
    if (!_ready) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await Repos.notifications.removeDevice(token);
    } catch (_) {}
  }

  /// فتح الشاشة المناسبة حسب بيانات الإشعار
  static void openFromData(Map<String, dynamic> data) {
    final r = _router;
    if (r == null) return;
    String? s(String k) => data[k]?.toString().replaceAll('"', '');
    if (s('conversation_id') != null) {
      r.push('/chat/${s('conversation_id')}');
    } else if (s('order_id') != null) {
      r.push('/order/${s('order_id')}');
    } else if (s('product_id') != null) {
      r.push('/product/${s('product_id')}');
    } else {
      r.push('/notifications');
    }
  }
}
