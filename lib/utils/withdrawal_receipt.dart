import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/api_client.dart';
import '../services/api_exception.dart';
import 'file_share.dart';

/// رابط إيصال تحويل السحب (نفس رابط الموقع؛ البائع صاحب الطلب أو المدير).
String withdrawalReceiptPath(int withdrawalId) =>
    '/withdrawals/$withdrawalId/receipt';

/// هل الملف PDF؟ (أول أربعة بايتات %PDF)
bool isPdfBytes(Uint8List bytes) =>
    bytes.length >= 4 &&
    bytes[0] == 0x25 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x44 &&
    bytes[3] == 0x46;

/// يفتح إيصال التحويل: PDF في المعاينة، والصورة في نافذة تكبير.
Future<void> openWithdrawalReceipt(BuildContext context, int withdrawalId,
    {Future<Uint8List> Function(String path)? fetch}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final path = withdrawalReceiptPath(withdrawalId);
    final bytes = await (fetch ?? ApiClient().getBytes)(path);
    if (!context.mounted) return;
    if (isPdfBytes(bytes)) {
      await openPdfBytes(bytes, 'withdrawal-$withdrawalId-receipt.pdf');
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        key: const ValueKey('withdrawal-receipt-image'),
        child: InteractiveViewer(
            child: Image.memory(bytes, fit: BoxFit.contain)),
      ),
    );
  } on ApiException catch (e) {
    messenger.showSnackBar(SnackBar(content: AppText(e.message)));
  }
}
