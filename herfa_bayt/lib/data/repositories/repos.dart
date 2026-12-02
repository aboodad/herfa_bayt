import 'admin_repository.dart';
import 'auth_repository.dart';
import 'catalog_repository.dart';
import 'chat_repository.dart';
import 'customer_repository.dart';
import 'family_repository.dart';
import 'marketing_repository.dart';
import 'notification_repository.dart';
import 'order_repository.dart';
import 'settings_repository.dart';

/// نقطة وصول واحدة لكل المستودعات (Repositories).
///
/// بدل إنشاء نسخة جديدة في كل شاشة، نستخدم: Repos.catalog.products(...)
/// المستودعات لا تحمل حالة، فنسخة واحدة لكل منها تكفي طوال عمر التطبيق.
class Repos {
  Repos._();
  static final auth = AuthRepository();
  static final settings = SettingsRepository();
  static final catalog = CatalogRepository();
  static final orders = OrderRepository();
  static final marketing = MarketingRepository();
  static final customer = CustomerRepository();
  static final family = FamilyRepository();
  static final admin = AdminRepository();
  static final chat = ChatRepository();
  static final notifications = NotificationRepository();
}
