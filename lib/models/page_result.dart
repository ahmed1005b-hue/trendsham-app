/// صفحة واحدة من قائمة يقسّمها السيرفر (paginate): العناصر ورقم الصفحة وآخر صفحة.
class PageResult<T> {
  const PageResult({
    required this.items,
    this.currentPage = 1,
    this.lastPage = 1,
    this.total,
    this.extra = const {},
  });

  final List<T> items;
  final int currentPage;
  final int lastPage;

  /// عدد العناصر في كل الصفحات إن أرسله السيرفر.
  final int? total;

  /// حقول إضافية في الرد بجانب data/meta (مثل الملخصات والعدادات).
  final Map<String, dynamic> extra;

  bool get hasMore => currentPage < lastPage;

  /// يقرأ {data: [...], meta: {current_page, last_page}}، أو قائمة بلا تقسيم.
  /// [page] احتياط لو غاب meta (رد غير مقسّم = صفحة واحدة).
  factory PageResult.fromJson(
    dynamic json,
    T Function(Map<String, dynamic> item) mapper, {
    int page = 1,
  }) {
    final List raw;
    Map meta = const {};
    var extra = const <String, dynamic>{};
    if (json is List) {
      raw = json;
    } else if (json is Map &&
        json['data'] is Map &&
        (json['data'] as Map)['data'] is List) {
      // {data: paginator} ← الصفحة داخل data
      return PageResult.fromJson(json['data'], mapper, page: page);
    } else if (json is Map) {
      raw = json['data'] is List ? json['data'] as List : const [];
      if (json['meta'] is Map) {
        meta = json['meta'] as Map;
      } else if (json['current_page'] != null) {
        // paginate() بلا Resource: الحقول في الجذر
        meta = json;
      }
      extra = {
        for (final e in json.entries)
          if (e.key != 'data' && e.key != 'meta' && e.key != 'links')
            '${e.key}': e.value,
      };
    } else {
      raw = const [];
    }
    final current = (meta['current_page'] as num?)?.toInt() ?? page;
    final last = (meta['last_page'] as num?)?.toInt() ?? current;
    return PageResult(
      items: [
        for (final item in raw)
          if (item is Map) mapper(Map<String, dynamic>.from(item)),
      ],
      currentPage: current,
      lastPage: last < current ? current : last,
      total: (meta['total'] as num?)?.toInt() ?? (json is List ? raw.length : null),
      extra: extra,
    );
  }
}
