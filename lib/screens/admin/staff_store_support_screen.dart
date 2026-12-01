import 'dart:async';

import 'package:flutter/material.dart';
import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/admin_operations_service.dart';
import '../../services/api_client.dart';
import '../seller/seller_dashboard_tab.dart';

/// فريق الدعم داخل لوحة متجر بإذن البائع (مثل شريط «وضع الدعم» في الموقع):
/// لوحة البائع بلا المحفظة والدعم والرسائل، وشريط فيه اسم المتجر والوقت المتبقي وزر الخروج.
/// كل الطلبات أثناءها تحمل توكن الدعم؛ السيرفر يمنع ما ليس مسموحاً ويسجّل كل تغيير.
class StaffStoreSupportScreen extends StatefulWidget {
  const StaffStoreSupportScreen({
    super.key,
    required this.session,
    this.service,
    this.storeHome,
  });

  final StoreSupportSession session;
  final AdminOperationsService? service;

  /// للاختبار: بديل لوحة البائع.
  final Widget? storeHome;

  @override
  State<StaffStoreSupportScreen> createState() =>
      _StaffStoreSupportScreenState();
}

class _StaffStoreSupportScreenState extends State<StaffStoreSupportScreen> {
  late final AdminOperationsService _service =
      widget.service ?? AdminOperationsService();
  Timer? _ticker;
  Duration _remaining = Duration.zero;
  bool _leaving = false;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    ApiClient.startSupportAccess(widget.session.token, onEnded: _onEnded);
    _remaining = widget.session.remaining();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    if (ApiClient.supportAccessToken == widget.session.token) {
      ApiClient.endSupportAccess();
    }
    super.dispose();
  }

  void _tick() {
    if (!mounted) return;
    final left = widget.session.remaining();
    if (left == Duration.zero) {
      ApiClient.endSupportAccess(
          message: 'انتهت مدة الدخول إلى لوحة المتجر.');
      return;
    }
    setState(() => _remaining = left);
  }

  /// أنهى السيرفر «وضع الدعم» أو انتهت المدة: تُغلق لوحة المتجر وما فوقها.
  void _onEnded(String message) {
    if (!mounted || _closed) return;
    _closed = true;
    final route = ModalRoute.of(context);
    final navigator = Navigator.of(context);
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: AppText(message)));
    if (route != null) {
      navigator.popUntil((r) => r == route);
    }
    if (navigator.canPop()) navigator.pop();
  }

  Future<void> _leave() async {
    if (_leaving || _closed) return;
    setState(() => _leaving = true);
    try {
      await _service.leaveStore();
    } catch (_) {
      // التوكن يُغلق محلياً على أي حال، وتنتهي مدته على السيرفر
    }
    ApiClient.endSupportAccess();
    if (!mounted) return;
    _closed = true;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: AppText('خرجت من لوحة المتجر.')));
    Navigator.of(context).pop();
  }

  String _clock(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _clock(_remaining);
    return PopScope(
      canPop: _closed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        body: widget.storeHome ?? const SellerDashboardTab(supportMode: true),
        bottomNavigationBar: Material(
          color: AppColors.emerald,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  const Icon(Icons.headset_mic_outlined, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const AppText('أنت في لوحة متجر',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 12)),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(widget.session.storeName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                        AppText('الوقت المتبقي: $remaining',
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _leaving ? null : _leave,
                    child: const AppText('الخروج من لوحة المتجر'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
