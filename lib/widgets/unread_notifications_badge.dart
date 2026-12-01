import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/profile_and_notifications_service.dart';
import '../services/push_service.dart';

/// عدد الإشعارات غير المقروءة، مشترك بين كل أجراس التطبيق.
class UnreadNotifications {
  UnreadNotifications._();

  static final ValueNotifier<int> count = ValueNotifier<int>(0);

  /// الاختبارات تستبدله حتى لا تتصل بالشبكة.
  @visibleForTesting
  static Future<int> Function() loader = () => NotificationService().unreadCount();

  static Future<void> refresh() async {
    try {
      count.value = await loader();
    } catch (_) {
      // بلا اتصال: يبقى العدد السابق
    }
  }
}

/// يضع عدد غير المقروء فوق أيقونة الجرس (للمستخدم المسجّل فقط)،
/// ويتحدّث عند فتح الشاشة وعند وصول إشعار والتطبيق مفتوح.
class UnreadNotificationsBadge extends StatefulWidget {
  const UnreadNotificationsBadge({super.key, required this.child});

  final Widget child;

  @override
  State<UnreadNotificationsBadge> createState() =>
      _UnreadNotificationsBadgeState();
}

class _UnreadNotificationsBadgeState extends State<UnreadNotificationsBadge> {
  @override
  void initState() {
    super.initState();
    PushService.instance.incoming.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    PushService.instance.incoming.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (!mounted || !(context.read<AuthProvider?>()?.isLoggedIn ?? false)) {
      return;
    }
    UnreadNotifications.refresh();
  }

  @override
  Widget build(BuildContext context) {
    // بعض الاختبارات تبني الشاشة بلا AuthProvider: الشارة تختفي فقط
    final loggedIn = context.watch<AuthProvider?>()?.isLoggedIn ?? false;
    return ValueListenableBuilder<int>(
      valueListenable: UnreadNotifications.count,
      builder: (context, count, child) => Badge(
        key: const ValueKey('unread-notifications-badge'),
        isLabelVisible: loggedIn && count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        child: child,
      ),
      child: widget.child,
    );
  }
}
