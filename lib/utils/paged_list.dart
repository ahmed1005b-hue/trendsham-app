import 'package:flutter/material.dart';

import '../models/page_result.dart';
import '../services/api_exception.dart';

/// قائمة يقسّمها السيرفر صفحات: تحمّل الأولى، ثم التالية عند الاقتراب من النهاية
/// (تصفح لا نهائي كما في البحث وصفحة المتجر). الردود المتأخرة لتحميل قديم تُهمل.
class PagedList<T> extends ChangeNotifier {
  PagedList(this._fetch, {this.errorMessage = 'تعذّر تحميل القائمة.'});

  Future<PageResult<T>> Function(int page) _fetch;

  /// رسالة الخطأ لغير ApiException.
  final String errorMessage;

  List<T> _items = [];
  bool _loaded = false;
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  int _page = 0;
  int _lastPage = 1;
  int _seq = 0;
  Map<String, dynamic> _extra = const {};
  int? _total;

  List<T> get items => _items;

  /// وصلت الصفحة الأولى مرة واحدة على الأقل.
  bool get loaded => _loaded;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  String? get error => _error;
  bool get hasMore => _page < _lastPage;

  /// حقول الرد الإضافية من آخر صفحة أولى (ملخصات، عدادات...).
  Map<String, dynamic> get extra => _extra;

  /// عدد العناصر الكلي من السيرفر (أو المحمّل إن لم يرسله).
  int get total => _total ?? _items.length;

  bool _disposed = false;

  /// يغيّر مصدر الصفحات (فلتر جديد) ويعيد التحميل من الصفحة الأولى.
  Future<void> reload(Future<PageResult<T>> Function(int page) fetch) {
    _fetch = fetch;
    return refresh();
  }

  /// الصفحة الأولى من جديد؛ أي تحميل سابق قيد التنفيذ يُهمل.
  Future<void> refresh() async {
    final seq = ++_seq;
    _loading = true;
    _loadingMore = false;
    _error = null;
    _notify();
    try {
      final result = await _fetch(1);
      if (seq != _seq) return;
      _items = List<T>.of(result.items);
      _page = result.currentPage;
      _lastPage = result.lastPage;
      _extra = result.extra;
      _total = result.total;
      _loaded = true;
    } on ApiException catch (e) {
      if (seq != _seq) return;
      _error = e.message;
    } catch (_) {
      if (seq != _seq) return;
      _error = errorMessage;
    } finally {
      if (seq == _seq) {
        _loading = false;
        _notify();
      }
    }
  }

  /// الصفحة التالية إن وُجدت؛ الخطأ هنا لا يمسح ما حُمّل (يُعاد عند التمرير مجدداً).
  Future<void> loadMore() async {
    if (_loading || _loadingMore || !hasMore || !_loaded) return;
    final seq = _seq;
    _loadingMore = true;
    _notify();
    try {
      final result = await _fetch(_page + 1);
      if (seq != _seq) return;
      _items = [..._items, ...result.items];
      _page = result.currentPage;
      _lastPage = result.lastPage;
    } catch (_) {
      // نترك الصفحة كما هي؛ التمرير التالي يحاول مرة أخرى
    } finally {
      if (seq == _seq) {
        _loadingMore = false;
        _notify();
      }
    }
  }

  /// تعديل محلي لعنصر أو حذفه بعد إجراء ناجح (بدون إعادة تحميل كل الصفحات).
  void replaceItems(List<T> items) {
    _items = items;
    _notify();
  }

  /// يوضع في NotificationListener<ScrollNotification>: يحمّل التالية قرب النهاية.
  bool onScroll(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical &&
        notification.metrics.extentAfter < 600) {
      loadMore();
    }
    return false;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// مؤشر صغير أسفل القائمة أثناء تحميل الصفحة التالية.
class PagedListFooter extends StatelessWidget {
  const PagedListFooter({super.key, required this.list});

  final PagedList list;

  @override
  Widget build(BuildContext context) {
    if (!list.loadingMore) return const SizedBox.shrink();
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      ),
    );
  }
}
