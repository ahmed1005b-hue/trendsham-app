import 'package:flutter/material.dart';

import '../../services/admin_operations_service.dart';
import '../../services/admin_review_service.dart';
import '../../services/admin_tools_service.dart';
import '../admin/admin_assistant_screen.dart';
import '../admin/admin_order_detail_screen.dart';
import '../admin/admin_products_screen.dart';
import '../admin/admin_returns_screen.dart';
import '../admin/admin_support_screen.dart';
import '../store/store_screen.dart';

/// الشاشة التي تفتح مهمة أو نتيجة بحث (نفس صفحات المدير والموظف).
Widget? staffItemScreen(String type, int id, {required bool employeeMode}) {
  switch (type) {
    case 'chat':
      return AdminChatScreen(
          chatId: id,
          service: employeeMode ? AdminToolsService.employee() : null);
    case 'return':
      return AdminReturnDetailScreen(
          returnId: id,
          service: employeeMode ? AdminReviewService.employee() : null);
    case 'order':
      return AdminOrderDetailScreen(orderId: id, employeeMode: employeeMode);
    case 'support':
      return AdminSupportDetailScreen(
          conversationId: id,
          service: employeeMode ? AdminOperationsService.employee() : null);
    case 'product':
      return AdminProductsScreen(employeeMode: employeeMode);
    case 'store':
      return StoreScreen(storeId: id);
  }
  return null;
}

/// يفتح الشاشة، والدالة تُستبدل في الاختبار.
typedef StaffItemOpener = Future<void> Function(
    BuildContext context, String type, int id);

Future<void> openStaffItem(BuildContext context, String type, int id,
    {required bool employeeMode}) async {
  final screen = staffItemScreen(type, id, employeeMode: employeeMode);
  if (screen == null) return;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
}
