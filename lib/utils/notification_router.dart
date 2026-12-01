import 'package:flutter/material.dart';

import '../screens/admin/admin_coupon_campaigns_screen.dart';
import '../screens/admin/admin_daily_deals_screen.dart';
import '../screens/admin/admin_order_detail_screen.dart';
import '../screens/admin/admin_orders_screen.dart';
import '../screens/admin/admin_payment_refunds_screen.dart';
import '../screens/admin/admin_products_screen.dart';
import '../screens/admin/admin_returns_screen.dart';
import '../screens/admin/admin_seller_coupons_screen.dart';
import '../screens/admin/admin_sellers_screen.dart';
import '../screens/admin/admin_showcases_screen.dart';
import '../screens/admin/admin_withdrawals_screen.dart';
import '../screens/cart/cart_screen.dart';
import '../screens/coupons/my_coupons_screen.dart';
import '../screens/gift_cards/gift_cards_screen.dart';
import '../screens/loyalty/invite_friends_screen.dart';
import '../screens/loyalty/my_points_screen.dart';
import '../screens/messages/buyer_seller_messages_screen.dart';
import '../screens/notifications/notifications_screen.dart';
import '../screens/orders/order_detail_screen.dart';
import '../screens/product/product_detail_screen.dart';
import '../screens/returns/return_detail_screen.dart';
import '../screens/seller/seller_return_detail_screen.dart';
import '../screens/seller/seller_coupons_screen.dart';
import '../screens/seller/seller_order_detail_screen.dart';
import '../screens/seller/seller_orders_screen.dart';
import '../screens/seller/seller_products_screen.dart';
import '../screens/seller/seller_support_detail_screen.dart';
import '../screens/seller/seller_support_screen.dart';
import '../screens/seller/seller_wallet_screen.dart';
import '../screens/store/store_screen.dart';

/// يفتح الشاشة المناسبة لإشعار ({screen, id} القادمة من الخادم)،
/// سواء ضغط المستخدم على إشعار الهاتف أو على إشعار في الجرس.
class NotificationRouter {
  NotificationRouter._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  /// الشاشة لهذا الهدف؛ أي قيمة غير معروفة أو معرّف ناقص ← قائمة الإشعارات.
  static Widget widgetFor(String? screen, String? id) {
    final intId = int.tryParse(id ?? '');
    final hasText = id != null && id.isNotEmpty;

    switch (screen) {
      case 'order':
        if (intId != null) return OrderDetailScreen(orderId: intId);
        break;
      case 'conversation':
        if (intId != null) return BuyerSellerMessagesScreen(conversationId: intId);
        break;
      case 'product':
        if (hasText) return ProductDetailScreen(slug: id);
        break;
      case 'store':
        if (intId != null) return StoreScreen(storeId: intId);
        break;
      case 'coupons':
        return const MyCouponsScreen();
      case 'points':
        return const MyPointsScreen();
      case 'cart':
        return const CartScreen();
      case 'referrals':
        return const InviteFriendsScreen();
      case 'gift_cards':
        return const GiftCardsScreen();
      case 'return':
        if (intId != null) return ReturnDetailScreen(returnId: intId);
        break;
      case 'seller_return':
        if (intId != null) return SellerReturnDetailScreen(returnId: intId);
        break;
      case 'seller_order':
        if (intId != null) return SellerOrderDetailScreen(orderId: intId);
        return const SellerOrdersScreen();
      case 'seller_coupon':
        return const SellerCouponsScreen();
      case 'seller_wallet':
        return const SellerWalletScreen();
      case 'seller_products':
        return const SellerProductsScreen();
      case 'support':
        if (intId != null) {
          return SellerSupportDetailScreen(
              conversationId: intId, subject: 'الدعم الفني', staffName: '');
        }
        return const SellerSupportScreen();
    }
    return const NotificationsScreen();
  }

  /// إشعارات المدير والموظف تحمل رابط صفحة الإدارة في الموقع (لا شاشة تطبيق):
  /// نفتح الشاشة المقابلة في التطبيق، أو null إن لم يكن لها مقابل.
  static Widget? staffWidgetForLink(String? link) {
    if (link == null || link.trim().isEmpty) return null;
    var path = Uri.tryParse(link.trim())?.path ?? '';
    final publicAt = path.indexOf('/public/');
    if (publicAt >= 0) path = path.substring(publicAt + '/public'.length);
    path = path.replaceAll(RegExp(r'^/+|/+$'), '');

    final orderMatch = RegExp(r'^(admin|employee)/orders/(\d+)$').firstMatch(path);
    if (orderMatch != null) {
      return AdminOrderDetailScreen(
        orderId: int.parse(orderMatch.group(2)!),
        employeeMode: orderMatch.group(1) == 'employee',
      );
    }
    final returnMatch = RegExp(r'^admin/returns/(\d+)$').firstMatch(path);
    if (returnMatch != null) {
      return AdminReturnDetailScreen(returnId: int.parse(returnMatch.group(1)!));
    }
    return switch (path) {
      'admin/orders' => const AdminOrdersScreen(),
      'employee/orders' => const AdminOrdersScreen(employeeMode: true),
      'admin/products' => const AdminProductsScreen(),
      'employee/products' => const AdminProductsScreen(employeeMode: true),
      'admin/returns' => const AdminReturnsScreen(),
      'admin/withdrawals' => const AdminWithdrawalsScreen(),
      'admin/payments/refunds' => const AdminPaymentRefundsScreen(),
      'admin/daily-deals' => const AdminDailyDealsScreen(),
      'admin/showcase-slots' || 'admin/showcases' => const AdminShowcasesScreen(),
      'admin/sellers' => const AdminSellersScreen(),
      'admin/seller-coupons' => const AdminSellerCouponsScreen(),
      'admin/coupon-campaigns' => const AdminCouponCampaignsScreen(),
      _ => null,
    };
  }

  static Future<void> open(String? screen, String? id) async {
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    await nav.push(
      MaterialPageRoute(builder: (_) => widgetFor(screen, id)),
    );
  }
}
