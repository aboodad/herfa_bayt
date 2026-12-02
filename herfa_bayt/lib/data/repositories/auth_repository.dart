import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/enums.dart';
import '../models/user_models.dart';

/// كل عمليات المصادقة (Supabase Auth) وقراءة الملف الشخصي.
///
/// طرق الدخول الثلاث التي يختار الأدمن بينها (app_settings.auth.method):
///  - email : بريد وكلمة مرور
///  - phone : رمز تحقق OTP على الجوال (يحتاج مزود SMS مفعّل في Supabase)
///  - none  : حساب ضيف (Anonymous) + اسم ورقم يُطلبان عند أول طلب
/// بعد إنشاء الحساب يُنشئ المشغل handle_new_user صف profiles تلقائيًا.
/// مرتبط بـ: شاشات الدخول والتسجيل، SessionController.
class AuthRepository {
  SupabaseClient get _db => Supabase.instance.client;

  User? get currentUser => _db.auth.currentUser;
  Stream<AuthState> get onAuthChange => _db.auth.onAuthStateChange;

  Future<void> signInWithEmail(String email, String password) =>
      _db.auth.signInWithPassword(email: email.trim(), password: password);

  /// إنشاء حساب بالبريد. role يُقرأ في handle_new_user لتحديد الدور.
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    required UserRole role,
  }) =>
      _db.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': fullName.trim(), 'phone': phone.trim(), 'role': role.db},
      );

  /// إرسال رمز OTP للجوال (للدخول أو للتسجيل)
  Future<void> sendPhoneOtp(String phone, {String? fullName, UserRole role = UserRole.customer}) =>
      _db.auth.signInWithOtp(
        phone: phone.trim(),
        data: {'full_name': fullName?.trim(), 'role': role.db, 'phone': phone.trim()},
      );

  Future<void> verifyPhoneOtp(String phone, String code) =>
      _db.auth.verifyOTP(type: OtpType.sms, phone: phone.trim(), token: code.trim());

  /// دخول كضيف (بدون مصادقة)
  Future<void> signInAsGuest() => _db.auth.signInAnonymously();

  /// ترقية حساب الضيف إلى حساب موثق بالبريد دون فقدان طلباته
  Future<void> upgradeGuestWithEmail(String email, String password) =>
      _db.auth.updateUser(UserAttributes(email: email.trim(), password: password));

  /// ترقية حساب الضيف برقم الجوال (يرسل OTP ثم verifyOTP بنوع phoneChange)
  Future<void> upgradeGuestWithPhone(String phone) => _db.auth.updateUser(UserAttributes(phone: phone.trim()));

  Future<void> verifyPhoneChange(String phone, String code) =>
      _db.auth.verifyOTP(type: OtpType.phoneChange, phone: phone.trim(), token: code.trim());

  Future<void> sendPasswordReset(String email) => _db.auth.resetPasswordForEmail(email.trim());

  Future<void> signOut() => _db.auth.signOut();

  /// حذف الحساب نهائيًا (دالة delete_my_account)
  Future<void> deleteAccount() async {
    await _db.rpc('delete_my_account');
    await _db.auth.signOut();
  }

  Future<Profile?> fetchMyProfile() async {
    final uid = currentUser?.id;
    if (uid == null) return null;
    final row = await _db.from('profiles').select().eq('id', uid).maybeSingle();
    return row == null ? null : Profile.fromMap(row);
  }

  Future<void> updateMyProfile({String? fullName, String? phone, int? cityId, String? avatarUrl}) async {
    await _db.from('profiles').update({
      if (fullName != null) 'full_name': fullName.trim(),
      if (phone != null) 'phone': phone.trim(),
      if (cityId != null) 'city_id': cityId,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
    }).eq('id', currentUser!.id);
  }
}
