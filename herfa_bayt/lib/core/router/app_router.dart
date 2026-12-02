import 'package:go_router/go_router.dart';

import '../../data/models/catalog_models.dart';
import '../../data/models/enums.dart';
import '../../features/admin/admin_shell.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/otp_screen.dart';
import '../../features/auth/pending_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/auth/upgrade_account_screen.dart';
import '../../features/customer/cart/cart_screen.dart';
import '../../features/customer/cart/checkout_screen.dart';
import '../../features/customer/catalog/category_screen.dart';
import '../../features/customer/catalog/family_store_screen.dart';
import '../../features/customer/catalog/offers_screen.dart';
import '../../features/customer/catalog/product_details_screen.dart';
import '../../features/customer/catalog/search_screen.dart';
import '../../features/customer/customer_shell.dart';
import '../../features/customer/orders/review_screen.dart';
import '../../features/customer/profile/addresses_screen.dart';
import '../../features/customer/profile/favorites_screen.dart';
import '../../features/family/ads/family_marketing_screen.dart';
import '../../features/family/family_shell.dart';
import '../../features/family/products/product_form_screen.dart';
import '../../features/family/store/store_setup_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/onboarding/splash_screen.dart';
import '../../features/shared/chat/chat_screen.dart';
import '../../features/shared/chat/conversations_screen.dart';
import '../../features/shared/notifications/notifications_screen.dart';
import '../../features/shared/orders/order_details_screen.dart';
import '../../features/shared/settings/profile_edit_screen.dart';
import '../../features/shared/settings/settings_screen.dart';
import '../../features/shared/settings/static_page_screen.dart';
import '../../state/session_controller.dart';

/// خريطة التنقل في التطبيق + التوجيه التلقائي حسب الدور.
///
/// redirect يُنفذ عند كل تنقل وعند كل تغيّر في الجلسة (refreshListenable):
///  - غير مسجل ← الترحيب أو الدخول
///  - أدمن ← /admin ، عميل ← /customer
///  - أسرة بلا متجر ← /store-setup ، أسرة غير معتمدة ← /pending ، معتمدة ← /family
/// ويمنع أي دور من فتح واجهات دور آخر.
class AppRouter {
  AppRouter._();

  static String homeFor(SessionController s) => switch (s.role) {
        UserRole.admin => '/admin',
        UserRole.family => '/family',
        _ => '/customer',
      };

  static GoRouter create(SessionController session) => GoRouter(
        initialLocation: '/splash',
        refreshListenable: session,
        redirect: (context, state) {
          final loc = state.matchedLocation;
          if (!session.initialized) return loc == '/splash' ? null : '/splash';

          const authRoutes = {'/onboarding', '/login', '/register', '/otp'};
          final isPage = loc.startsWith('/page/');

          if (!session.isLoggedIn) {
            if (authRoutes.contains(loc) || isPage) return null;
            return session.onboardingSeen ? '/login' : '/onboarding';
          }

          final home = homeFor(session);
          if (authRoutes.contains(loc) || loc == '/splash') return home;

          // بوابة الأسرة: لا تدخل لوحة المتجر قبل إنشائه واعتماده
          if (session.role == UserRole.family) {
            final fam = session.myFamily;
            const allowedWhilePending = {'/pending', '/store-setup', '/chats', '/settings', '/notifications', '/profile-edit'};
            if (fam == null) return loc == '/store-setup' || isPage ? null : '/store-setup';
            if (fam.status != FamilyStatus.approved) {
              return allowedWhilePending.contains(loc) || loc.startsWith('/chat/') || isPage ? null : '/pending';
            }
            if (loc == '/pending' || loc == '/store-setup') return home;
          }

          if (loc.startsWith('/admin') && session.role != UserRole.admin) return home;
          if (loc.startsWith('/family/') || loc == '/family') {
            if (session.role != UserRole.family) return home;
          }
          if (loc.startsWith('/customer') && session.role != UserRole.customer) return home;
          return null;
        },
        routes: [
          GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
          GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
          GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
          GoRoute(
            path: '/register',
            builder: (_, s) => RegisterScreen(role: s.uri.queryParameters['role'] == 'family' ? UserRole.family : UserRole.customer),
          ),
          GoRoute(path: '/otp', builder: (_, s) => OtpScreen(args: s.extra as OtpArgs)),
          GoRoute(path: '/upgrade', builder: (_, __) => const UpgradeAccountScreen()),
          GoRoute(path: '/pending', builder: (_, __) => const PendingScreen()),
          GoRoute(path: '/store-setup', builder: (_, __) => const StoreSetupScreen()),

          // الواجهات الرئيسية الثلاث
          GoRoute(path: '/customer', builder: (_, __) => const CustomerShell()),
          GoRoute(path: '/family', builder: (_, __) => const FamilyShell()),
          GoRoute(path: '/admin', builder: (_, __) => const AdminShell()),

          // تصفح العميل
          GoRoute(path: '/product/:id', builder: (_, s) => ProductDetailsScreen(productId: s.pathParameters['id']!)),
          GoRoute(path: '/family-store/:id', builder: (_, s) => FamilyStoreScreen(familyId: s.pathParameters['id']!)),
          GoRoute(
            path: '/category/:id',
            builder: (_, s) => CategoryScreen(categoryId: int.parse(s.pathParameters['id']!), category: s.extra as ProductCategory?),
          ),
          GoRoute(path: '/search', builder: (_, s) => SearchScreen(initialQuery: s.uri.queryParameters['q'])),
          GoRoute(path: '/offers', builder: (_, __) => const OffersScreen()),
          GoRoute(path: '/cart', builder: (_, __) => const CartScreen()),
          GoRoute(path: '/checkout', builder: (_, __) => const CheckoutScreen()),
          GoRoute(path: '/review/:orderId', builder: (_, s) => ReviewScreen(orderId: s.pathParameters['orderId']!)),
          GoRoute(path: '/favorites', builder: (_, __) => const FavoritesScreen()),
          GoRoute(path: '/addresses', builder: (_, __) => const AddressesScreen()),

          // مشتركة بين الأدوار
          GoRoute(path: '/order/:id', builder: (_, s) => OrderDetailsScreen(orderId: s.pathParameters['id']!)),
          GoRoute(path: '/notifications', builder: (_, __) => const NotificationsScreen()),
          GoRoute(path: '/chats', builder: (_, __) => const ConversationsScreen()),
          GoRoute(path: '/chat/:id', builder: (_, s) => ChatScreen(conversationId: s.pathParameters['id']!)),
          GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
          GoRoute(path: '/profile-edit', builder: (_, __) => const ProfileEditScreen()),
          GoRoute(path: '/page/:slug', builder: (_, s) => StaticPageScreen(slug: s.pathParameters['slug']!)),

          // الأسرة المنتجة
          GoRoute(path: '/family/product-form', builder: (_, s) => ProductFormScreen(product: s.extra as Product?)),
          GoRoute(path: '/family/marketing', builder: (_, __) => const FamilyMarketingScreen()),
        ],
      );
}
