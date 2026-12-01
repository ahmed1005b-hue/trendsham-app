import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../config/theme.dart';
import '../../models/notification.dart';
import '../../services/profile_and_notifications_service.dart';
import '../../services/push_service.dart';
import '../../utils/notification_router.dart';
import '../../utils/paged_list.dart';
import 'notification_settings_screen.dart';
import '../../widgets/app_state_message.dart';
import '../../widgets/unread_notifications_badge.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final NotificationService _notificationService = NotificationService();
  late final PagedList<AppNotification> _paged = PagedList<AppNotification>(
    (page) => _notificationService.list(page: page),
    errorMessage: 'تعذّر تحميل الإشعارات.',
  )..addListener(_onPageChanged);

  List<AppNotification>? get _notifications =>
      _paged.loaded ? _paged.items : null;
  String? get _error => _paged.error;

  @override
  void initState() {
    super.initState();
    _load();
    PushService.instance.incoming.addListener(_load);
  }

  @override
  void dispose() {
    PushService.instance.incoming.removeListener(_load);
    _paged.dispose();
    super.dispose();
  }

  void _onPageChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    if (!mounted) return;
    await _paged.refresh();
    UnreadNotifications.refresh();
  }

  /// يعلّمه مقروءاً ثم يفتح الشاشة المرتبطة به (طلب، محادثة، منتج…) إن وُجدت.
  Future<void> _open(AppNotification n) async {
    if (!n.read) {
      try {
        await _notificationService.markRead(n.id);
        // محلياً: لا نعيد تحميل القائمة فيضيع موضع التمرير والصفحات المحمّلة
        _paged.replaceItems([
          for (final item in _paged.items) item.id == n.id ? item.markedRead() : item,
        ]);
        UnreadNotifications.refresh();
      } catch (_) {}
    }
    final screen = n.targetScreen;
    // إشعارات الإدارة: الرابط يشير لصفحة إدارة لها شاشة في التطبيق
    final staffTarget = screen == null || screen == 'notifications'
        ? NotificationRouter.staffWidgetForLink(n.link)
        : null;
    if (!mounted) return;
    if (staffTarget != null) {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => staffTarget));
    } else if (screen != null && screen != 'notifications') {
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => NotificationRouter.widgetFor(screen, n.targetId),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const AppText('الإشعارات'),
        actions: [
          IconButton(
            tooltip: context.tr('إعدادات الإشعارات'),
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const NotificationSettingsScreen(),
            )),
          ),
        ],
      ),
      body: RefreshIndicator(
          onRefresh: _load, color: AppColors.emerald, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_error != null) {
      return AppStateMessage(
          message: _error!, icon: Icons.error_outline, onRetry: _load);
    }
    if (_notifications == null) {
      return const LoadingIndicator();
    }
    if (_notifications!.isEmpty) {
      return const AppStateMessage(
          message: 'لا يوجد إشعارات.', icon: Icons.notifications_none);
    }

    return NotificationListener<ScrollNotification>(
      onNotification: _paged.onScroll,
      child: ListView.separated(
      itemCount: _notifications!.length + 1,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        if (index == _notifications!.length) {
          return PagedListFooter(list: _paged);
        }
        final n = _notifications![index];
        return ListTile(
          tileColor: n.read
              ? null
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          leading: Icon(
            n.read ? Icons.notifications_none : Icons.notifications_active,
            color: n.read ? AppColors.muted : AppColors.emerald,
          ),
          title: AppText(n.title,
              style: TextStyle(
                  fontWeight: n.read ? FontWeight.normal : FontWeight.bold)),
          subtitle: n.body != null ? AppText(n.body!) : null,
          trailing: (n.targetScreen != null &&
                      n.targetScreen != 'notifications') ||
                  NotificationRouter.staffWidgetForLink(n.link) != null
              ? const Icon(Icons.chevron_left, color: AppColors.muted)
              : null,
          onTap: () => _open(n),
        );
      },
      ),
    );
  }
}
