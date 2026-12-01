import 'package:flutter/material.dart';

import '../providers/auth_provider.dart';
import '../screens/auth/login_screen.dart';
import '../screens/home/main_screen.dart';
import '../services/api_client.dart';

/// انتهت الجلسة على السيرفر (رد 401 على طلب يحمل توكن الدخول):
/// نغلق الجلسة محلياً ونفتح شاشة الدخول فوق الصفحة الرئيسية مع رسالة السبب.
class SessionExpiryHandler {
  SessionExpiryHandler(this.auth, this.navigatorKey);

  final AuthProvider auth;
  final GlobalKey<NavigatorState> navigatorKey;
  bool _handling = false;

  /// يربط المعالج بـ [ApiClient.onUnauthorized].
  void install() {
    ApiClient.onUnauthorized = handle;
  }

  Future<void> handle(String message) async {
    // زائر أو جلسة أُغلقت للتو: لا شيء (يمنع التكرار مع عدة طلبات متزامنة)
    if (_handling || !auth.isLoggedIn) return;
    _handling = true;
    try {
      // التنقل أولاً ثم إغلاق الجلسة: لوحات العمل تُزال قبل أن تعيد بناء نفسها
      final nav = navigatorKey.currentState;
      if (nav != null) {
        nav.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainScreen()),
          (route) => false,
        );
        nav.push(
          MaterialPageRoute(
            builder: (_) => LoginScreen(initialMessage: message),
          ),
        );
      }
      try {
        await auth.closeLocalSession();
      } catch (_) {
        // تعذّر مسح التوكن من التخزين: الجلسة أُغلقت في الواجهة على كل حال
      }
    } finally {
      _handling = false;
    }
  }
}
