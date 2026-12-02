import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// الأنواع الثابتة المطابقة لأنواع enum في قاعدة البيانات (001_schema.sql).
/// كل نوع يعرف قيمته في قاعدة البيانات (db) واسمه بالعربية (label).

enum UserRole {
  customer('customer', 'عميل'),
  family('family', 'أسرة منتجة'),
  admin('admin', 'إدارة');

  const UserRole(this.db, this.label);
  final String db;
  final String label;
  static UserRole from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => customer);
}

enum FamilyStatus {
  pending('pending', 'بانتظار الاعتماد', AppColors.warning),
  approved('approved', 'معتمدة', AppColors.success),
  rejected('rejected', 'مرفوضة', AppColors.error),
  suspended('suspended', 'موقوفة', AppColors.inkMuted);

  const FamilyStatus(this.db, this.label, this.color);
  final String db;
  final String label;
  final Color color;
  static FamilyStatus from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => pending);
}

enum ModerationStatus {
  pendingReview('pending_review', 'قيد المراجعة', AppColors.warning),
  approved('approved', 'منشور', AppColors.success),
  rejected('rejected', 'مرفوض', AppColors.error);

  const ModerationStatus(this.db, this.label, this.color);
  final String db;
  final String label;
  final Color color;
  static ModerationStatus from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => pendingReview);
}

/// حالات الطلب. (newOrder بدل new لأن new كلمة محجوزة في Dart)
enum OrderStatus {
  newOrder('new', 'جديد', AppColors.info),
  preparing('preparing', 'قيد التجهيز', AppColors.warning),
  ready('ready', 'جاهز', AppColors.saffron),
  completed('completed', 'مكتمل', AppColors.success),
  rejected('rejected', 'مرفوض', AppColors.error),
  cancelled('cancelled', 'ملغي', AppColors.error);

  const OrderStatus(this.db, this.label, this.color);
  final String db;
  final String label;
  final Color color;
  static OrderStatus from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => newOrder);

  bool get isOpen => this == newOrder || this == preparing || this == ready;
  bool get isClosedNegative => this == rejected || this == cancelled;

  /// المراحل الطبيعية للطلب (لرسم الشريط الزمني)
  static const flow = [newOrder, preparing, ready, completed];
}

enum PaymentMethod {
  cash('cash', 'نقدًا عند الاستلام'),
  transfer('transfer', 'حوالة / تحويل بنكي'),
  wallet('wallet', 'محفظة إلكترونية');

  const PaymentMethod(this.db, this.label);
  final String db;
  final String label;
  static PaymentMethod from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => cash);
}

enum DeliveryType {
  delivery('delivery', 'توصيل'),
  pickup('pickup', 'استلام من المنزل');

  const DeliveryType(this.db, this.label);
  final String db;
  final String label;
  static DeliveryType from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => delivery);
}

enum DiscountType {
  percent('percent', 'نسبة ٪'),
  fixed('fixed', 'مبلغ ثابت');

  const DiscountType(this.db, this.label);
  final String db;
  final String label;
  static DiscountType from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => percent);
}

enum AdType {
  product('product', 'منتج'),
  family('family', 'متجر أسرة'),
  category('category', 'تصنيف'),
  offers('offers', 'صفحة العروض'),
  url('url', 'رابط خارجي');

  const AdType(this.db, this.label);
  final String db;
  final String label;
  static AdType from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => offers);
}

enum ConversationType {
  customerFamily('customer_family'),
  familyAdmin('family_admin');

  const ConversationType(this.db);
  final String db;
  static ConversationType from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => customerFamily);
}

enum ConversationStatus {
  open('open', 'مفتوحة', AppColors.info),
  inProgress('in_progress', 'قيد المعالجة', AppColors.warning),
  closed('closed', 'مغلقة', AppColors.inkMuted);

  const ConversationStatus(this.db, this.label, this.color);
  final String db;
  final String label;
  final Color color;
  static ConversationStatus from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => open);
}

enum MessageType {
  text('text'),
  image('image'),
  audio('audio'),
  product('product');

  const MessageType(this.db);
  final String db;
  static MessageType from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => text);
}

enum ReportTarget {
  product('product', 'منتج'),
  family('family', 'أسرة'),
  order('order', 'طلب'),
  user('user', 'مستخدم'),
  review('review', 'تقييم'),
  conversation('conversation', 'محادثة');

  const ReportTarget(this.db, this.label);
  final String db;
  final String label;
  static ReportTarget from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => product);
}

enum ReportStatus {
  open('open', 'مفتوح', AppColors.warning),
  resolved('resolved', 'تمت المعالجة', AppColors.success),
  dismissed('dismissed', 'مرفوض', AppColors.inkMuted);

  const ReportStatus(this.db, this.label, this.color);
  final String db;
  final String label;
  final Color color;
  static ReportStatus from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => open);
}

enum BroadcastAudience {
  allUsers('all_users', 'كل المستخدمين'),
  allCustomers('all_customers', 'العملاء فقط'),
  allFamilies('all_families', 'الأسر فقط');

  const BroadcastAudience(this.db, this.label);
  final String db;
  final String label;
  static BroadcastAudience from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => allUsers);
}

/// طريقة الدخول التي يحددها الأدمن لكل دور من شاشة إعدادات التسجيل
enum AuthMethod {
  none('none', 'بدون مصادقة (اسم ورقم فقط)'),
  email('email', 'بريد إلكتروني وكلمة مرور'),
  phone('phone', 'رقم الجوال برمز تحقق OTP');

  const AuthMethod(this.db, this.label);
  final String db;
  final String label;
  static AuthMethod from(String? v) => values.firstWhere((e) => e.db == v, orElse: () => email);
}
