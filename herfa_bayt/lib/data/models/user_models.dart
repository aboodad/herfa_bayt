import 'enums.dart';
import 'json_utils.dart';

/// الملف الشخصي للمستخدم (جدول profiles).
class Profile {
  const Profile({
    required this.id,
    required this.role,
    this.fullName,
    this.phone,
    this.avatarUrl,
    this.cityId,
    this.isAnonymous = false,
    this.isSuspended = false,
  });

  final String id;
  final UserRole role;
  final String? fullName;
  final String? phone;
  final String? avatarUrl;
  final int? cityId;
  final bool isAnonymous;
  final bool isSuspended;

  String get displayName => (fullName?.trim().isNotEmpty ?? false) ? fullName! : (isAnonymous ? 'ضيف' : 'مستخدم');

  factory Profile.fromMap(Json m) => Profile(
        id: m['id'],
        role: UserRole.from(m['role']),
        fullName: m['full_name'],
        phone: m['phone'],
        avatarUrl: m['avatar_url'],
        cityId: asIntOrNull(m['city_id']),
        isAnonymous: m['is_anonymous'] == true,
        isSuspended: m['status'] == 'suspended',
      );
}

/// مدينة (جدول cities)
class City {
  const City(this.id, this.name);
  final int id;
  final String name;
  factory City.fromMap(Json m) => City(asInt(m['id']), m['name']);
}

/// عنوان محفوظ للعميل (جدول addresses)
class Address {
  const Address({required this.id, required this.label, required this.details, this.cityId, this.cityName, this.isDefault = false});
  final int id;
  final String label;
  final String details;
  final int? cityId;
  final String? cityName;
  final bool isDefault;

  String get fullText => [if (cityName != null) cityName, details].join(' - ');

  factory Address.fromMap(Json m) => Address(
        id: asInt(m['id']),
        label: m['label'] ?? 'المنزل',
        details: m['details'] ?? '',
        cityId: asIntOrNull(m['city_id']),
        cityName: asJson(m['cities'])?['name'],
        isDefault: m['is_default'] == true,
      );
}

/// إعدادات التسجيل لدور واحد (جزء من app_settings.auth)
class RoleAuthSettings {
  const RoleAuthSettings({
    this.registrationOpen = true,
    this.method = AuthMethod.email,
    this.phoneVerificationRequired = false,
    this.guestBrowsing = true,
    this.maxOpenOrdersUnverified = 3,
    this.requireAdminApproval = true,
  });

  final bool registrationOpen;
  final AuthMethod method;
  final bool phoneVerificationRequired;
  final bool guestBrowsing;
  final int maxOpenOrdersUnverified;
  final bool requireAdminApproval;

  factory RoleAuthSettings.fromMap(Json? m) => RoleAuthSettings(
        registrationOpen: m?['registration_open'] ?? true,
        method: AuthMethod.from(m?['method']),
        phoneVerificationRequired: m?['phone_verification_required'] ?? false,
        guestBrowsing: m?['guest_browsing'] ?? true,
        maxOpenOrdersUnverified: asInt(m?['max_open_orders_unverified'], 3),
        requireAdminApproval: m?['require_admin_approval'] ?? true,
      );

  Json toCustomerMap() => {
        'registration_open': registrationOpen,
        'method': method.db,
        'phone_verification_required': phoneVerificationRequired,
        'guest_browsing': guestBrowsing,
        'guest_requires_account_at': 'checkout',
        'max_open_orders_unverified': maxOpenOrdersUnverified,
      };

  Json toFamilyMap() => {
        'registration_open': registrationOpen,
        // الأسرة لا تسجل "بدون مصادقة" لأن رقم الواتساب قناة الطلبات
        'method': method == AuthMethod.none ? AuthMethod.email.db : method.db,
        'require_admin_approval': requireAdminApproval,
      };

  RoleAuthSettings copyWith({
    bool? registrationOpen,
    AuthMethod? method,
    bool? phoneVerificationRequired,
    bool? guestBrowsing,
    int? maxOpenOrdersUnverified,
    bool? requireAdminApproval,
  }) =>
      RoleAuthSettings(
        registrationOpen: registrationOpen ?? this.registrationOpen,
        method: method ?? this.method,
        phoneVerificationRequired: phoneVerificationRequired ?? this.phoneVerificationRequired,
        guestBrowsing: guestBrowsing ?? this.guestBrowsing,
        maxOpenOrdersUnverified: maxOpenOrdersUnverified ?? this.maxOpenOrdersUnverified,
        requireAdminApproval: requireAdminApproval ?? this.requireAdminApproval,
      );
}

/// إعدادات المصادقة الكاملة كما يحفظها الأدمن
class AuthSettings {
  const AuthSettings({this.customer = const RoleAuthSettings(), this.family = const RoleAuthSettings(), this.closedMessage = 'التسجيل متوقف مؤقتًا'});
  final RoleAuthSettings customer;
  final RoleAuthSettings family;
  final String closedMessage;

  RoleAuthSettings forRole(UserRole role) => role == UserRole.family ? family : customer;

  factory AuthSettings.fromMap(Json? m) => AuthSettings(
        customer: RoleAuthSettings.fromMap(asJson(m?['customer'])),
        family: RoleAuthSettings.fromMap(asJson(m?['family'])),
        closedMessage: m?['closed_message'] ?? 'التسجيل متوقف مؤقتًا',
      );

  Json toMap() => {'customer': customer.toCustomerMap(), 'family': family.toFamilyMap(), 'closed_message': closedMessage};
}

/// إعدادات المحادثات (app_settings.chat)
class ChatSettings {
  const ChatSettings({this.enabled = true, this.filterContactsBeforeOrder = true, this.requireVerifiedCustomer = true});
  final bool enabled;
  final bool filterContactsBeforeOrder;
  final bool requireVerifiedCustomer;

  factory ChatSettings.fromMap(Json? m) => ChatSettings(
        enabled: m?['enabled'] ?? true,
        filterContactsBeforeOrder: m?['filter_contacts_before_order'] ?? true,
        requireVerifiedCustomer: m?['require_verified_customer'] ?? true,
      );

  Json toMap() => {
        'enabled': enabled,
        'filter_contacts_before_order': filterContactsBeforeOrder,
        'require_verified_customer': requireVerifiedCustomer,
      };

  ChatSettings copyWith({bool? enabled, bool? filter, bool? verified}) => ChatSettings(
        enabled: enabled ?? this.enabled,
        filterContactsBeforeOrder: filter ?? filterContactsBeforeOrder,
        requireVerifiedCustomer: verified ?? requireVerifiedCustomer,
      );
}
