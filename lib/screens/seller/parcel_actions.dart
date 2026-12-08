import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/order.dart';
import '../../services/api_exception.dart';
import '../../services/seller_service.dart';
import '../../utils/file_share.dart';
import '../../widgets/text_prompt_dialog.dart';
import '../../widgets/delivery_proof_view.dart';

/// خطوات طرد البائع المشتركة بين قائمة الطلبات وصفحة تفاصيل الطلب.

/// ملصق الشحنة يُطبع لكل طرد مفتوح؛ الطرد الملغي أو المرتجع لا يُشحن
bool canPrintParcelLabel(OrderItem item) =>
    item.orderId != null &&
    !const {'cancelled', 'returned'}.contains(item.parcelStatus);

void _snack(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: AppText(message)));
}

/// يفتح ملصق الشحنة PDF (طباعة / حفظ / مشاركة).
Future<void> printParcelLabel(BuildContext context, SellerService service,
    int orderId, String? orderNumber) async {
  try {
    final bytes = await service.parcelLabel(orderId);
    await openPdfBytes(bytes, 'label-${orderNumber ?? orderId}.pdf');
  } on ApiException catch (e) {
    if (context.mounted) _snack(context, e.message);
  } catch (_) {
    if (context.mounted) _snack(context, 'تعذّر تحميل ملصق الشحنة.');
  }
}

/// نسب خصم بطاقة الشكر (0 = بلا خصم) — نفس الموقع.
const thankYouPercents = [0, 5, 10, 15, 20];

/// بطاقة شكر للطرد: يختار البائع خصم للطلب الجاي (أو بلا خصم)،
/// فيصل الكوبون لمحفظة الزبون، ثم تفتح البطاقة PDF للطباعة.
Future<void> printThankYouCard(BuildContext context, SellerService service,
    int orderId, String? orderNumber) async {
  var percent = 10;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setInner) => AlertDialog(
        title: const AppText('بطاقة شكر'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppText('خصم للطلب الجاي'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in thankYouPercents)
                  ChoiceChip(
                    key: ValueKey('thank-you-percent-$p'),
                    label: p == 0 ? const AppText('بلا خصم') : Text('$p%'),
                    selected: percent == p,
                    onSelected: (_) => setInner(() => percent = p),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const AppText('إلغاء')),
          FilledButton(
              key: const ValueKey('thank-you-print'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const AppText('اطبع البطاقة')),
        ],
      ),
    ),
  );
  if (ok != true) return;

  try {
    await service.sendThankYouCoupon(orderId, percent);
    final bytes = await service.thankYouCard(orderId);
    await openPdfBytes(bytes, 'thank-you-${orderNumber ?? orderId}.pdf');
  } on ApiException catch (e) {
    if (context.mounted) _snack(context, e.message);
  } catch (_) {
    if (context.mounted) _snack(context, 'تعذّر تحميل بطاقة الشكر.');
  }
}

/// ينقل طرد البائع إلى حالة جديدة: تأكيد قبل الإلغاء، ورقم تتبع اختياري عند الشحن.
/// يعيد true إذا تغيّرت الحالة.
Future<bool> changeParcelStatus(BuildContext context, SellerService service,
    int orderId, String newStatus) async {
  // الإلغاء نهائي ويُبلَّغ به العميل: تأكيد وسبب مكتوب يصله (نفس الموقع)
  String? reason;
  if (newStatus == 'cancelled') {
    reason = await askCancelReason(context);
    if (reason == null) return false;
  }
  // عند الشحن: رقم التتبع من شركة الشحن (اختياري) ليتابع العميل طرده
  String? tracking;
  if (newStatus == 'shipped') {
    if (!context.mounted) return false;
    final controller = TextEditingController();
    final ok = await showDialogDisposing<bool>(
      context: context,
      dispose: [controller],
      builder: (ctx) => AlertDialog(
        title: const AppText('تم الشحن'),
        content: TextField(
          key: const ValueKey('tracking-number'),
          controller: controller,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(
              labelText: ctx.tr('رقم التتبع من شركة الشحن (عند الشحن)')),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const AppText('تراجع')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const AppText('حفظ')),
        ],
      ),
    );
    tracking = controller.text.trim();
    if (ok != true) return false;
  }
  // تم التسليم (طرد يوصله البائع): رمز الاستلام من الزبون أو صورة الطرد
  DeliveryProofInput? proof;
  if (newStatus == 'delivered') {
    if (!context.mounted) return false;
    proof = await askDeliveryProof(context);
    if (proof == null) return false;
  }
  try {
    await service.updateOrderStatus(orderId, newStatus,
        trackingNumber: tracking,
        reason: reason,
        deliveryCode: proof?.code,
        deliveryPhoto: proof?.photo);
    if (context.mounted) _snack(context, 'تم تحديث حالة الطلب بنجاح');
    return true;
  } on ApiException catch (e) {
    if (context.mounted) _snack(context, e.message);
  } catch (_) {
    if (context.mounted) _snack(context, 'تعذّر تحديث حالة الطلب');
  }
  return false;
}

/// يطلب سبب إلغاء الطرد (إلزامي، يصل للزبون). يعيد null إن تراجع البائع.
Future<String?> askCancelReason(BuildContext context) => showDialog<String>(
    context: context, builder: (_) => const _CancelReasonDialog());

class _CancelReasonDialog extends StatefulWidget {
  const _CancelReasonDialog();

  @override
  State<_CancelReasonDialog> createState() => _CancelReasonDialogState();
}

class _CancelReasonDialogState extends State<_CancelReasonDialog> {
  final _reason = TextEditingController();
  bool _missing = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _confirm() {
    final text = _reason.text.trim();
    if (text.isEmpty) {
      setState(() => _missing = true);
      return;
    }
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const AppText('إلغاء طردك؟'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppText(
                'الإلغاء نهائي ولا يمكن التراجع عنه، وسيُبلَّغ العميل بذلك.'),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('cancel-reason'),
              controller: _reason,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                labelText: context.tr('سبب الإلغاء (يصل للزبون)'),
                errorText: _missing
                    ? context.tr('اكتب سبب الإلغاء حتى يعرفه الزبون.')
                    : null,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const AppText('تراجع')),
        FilledButton(
          key: const ValueKey('cancel-confirm'),
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: _confirm,
          child: const AppText('نعم، ألغِ الطرد'),
        ),
      ],
    );
  }
}
