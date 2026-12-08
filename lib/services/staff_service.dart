import 'api_client.dart';

/// مهمة من «شغلي اليوم».
class StaffTask {
  const StaffTask({
    required this.type,
    required this.id,
    required this.title,
    required this.subtitle,
    this.since,
    this.claimedByMe = false,
    this.claimedBy,
  });

  /// chat, return, order, support, product
  final String type;
  final int id;
  final String title;
  final String subtitle;
  final DateTime? since;
  final bool claimedByMe;

  /// اسم من استلمها (null = ما حدا استلمها).
  final String? claimedBy;

  bool get isClaimed => claimedBy != null;

  factory StaffTask.fromJson(Map<String, dynamic> json) {
    final claim = json['claim'] is Map ? json['claim'] as Map : null;
    return StaffTask(
      type: json['type']?.toString() ?? '',
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      since: DateTime.tryParse(json['since']?.toString() ?? '')?.toLocal(),
      claimedByMe: claim?['mine'] == true,
      claimedBy: claim?['name']?.toString(),
    );
  }
}

/// ملاحظة تسليم وردية.
class ShiftNoteItem {
  const ShiftNoteItem(
      {required this.name,
      required this.mine,
      this.done,
      this.pending,
      this.at});

  final String name;
  final bool mine;
  final String? done;
  final String? pending;
  final DateTime? at;

  factory ShiftNoteItem.fromJson(Map<String, dynamic> json) => ShiftNoteItem(
        name: json['name']?.toString() ?? '',
        mine: json['mine'] == true,
        done: json['done']?.toString(),
        pending: json['pending']?.toString(),
        at: DateTime.tryParse(json['at']?.toString() ?? '')?.toLocal(),
      );
}

class StaffWork {
  const StaffWork({required this.tasks, required this.notes});

  final List<StaffTask> tasks;
  final List<ShiftNoteItem> notes;

  /// آخر ملاحظة من زميل (يشوفها الموظف أول ما يفتح).
  ShiftNoteItem? get latestFromOthers {
    for (final note in notes) {
      if (!note.mine) return note;
    }
    return null;
  }
}

/// نتيجة من البحث السريع.
class StaffSearchResult {
  const StaffSearchResult(
      {required this.type,
      required this.id,
      required this.title,
      required this.subtitle,
      this.slug});

  /// order, return, chat, support, product, store
  final String type;
  final int id;
  final String title;
  final String subtitle;
  final String? slug;

  factory StaffSearchResult.fromJson(Map<String, dynamic> json) =>
      StaffSearchResult(
        type: json['type']?.toString() ?? '',
        id: (json['id'] as num?)?.toInt() ?? 0,
        title: json['title']?.toString() ?? '',
        subtitle: json['subtitle']?.toString() ?? '',
        slug: json['slug']?.toString(),
      );
}

class StaffReplyItem {
  const StaffReplyItem(
      {required this.id,
      required this.title,
      required this.body,
      this.canDelete = false});

  final int id;
  final String title;
  final String body;
  final bool canDelete;

  factory StaffReplyItem.fromJson(Map<String, dynamic> json) => StaffReplyItem(
        id: (json['id'] as num?)?.toInt() ?? 0,
        title: json['title']?.toString() ?? '',
        body: json['body']?.toString() ?? '',
        canDelete: json['can_delete'] == true,
      );
}

class StaffGuideItem {
  const StaffGuideItem(
      {required this.id,
      required this.title,
      required this.steps,
      this.section});

  final int id;
  final String title;
  final String? section;
  final List<String> steps;

  factory StaffGuideItem.fromJson(Map<String, dynamic> json) => StaffGuideItem(
        id: (json['id'] as num?)?.toInt() ?? 0,
        title: json['title']?.toString() ?? '',
        section: json['section']?.toString(),
        steps: (json['steps'] as List? ?? const [])
            .map((s) => s.toString())
            .toList(),
      );
}

class StaffGuide {
  const StaffGuide(
      {required this.items, required this.sections, required this.canEdit});

  final List<StaffGuideItem> items;

  /// مفتاح القسم => اسمه بالعربي.
  final Map<String, String> sections;
  final bool canEdit;
}

/// أدوات فريق المنصة (المدير والموظف) — نفس صفحات الموقع تحت /staff.
class StaffService {
  StaffService({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  static List<Map<String, dynamic>> _maps(dynamic raw) => raw is List
      ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];

  static String _message(dynamic data) =>
      data is Map ? data['message']?.toString() ?? '' : '';

  Future<StaffWork> work() async {
    final data = await _api.get('/staff/work');
    return StaffWork(
      tasks: _maps(data['items']).map(StaffTask.fromJson).toList(),
      notes: _maps(data['notes']).map(ShiftNoteItem.fromJson).toList(),
    );
  }

  Future<String> claim(String type, int id) async => _message(
      await _api.post('/staff/work/claim', body: {'type': type, 'id': id}));

  Future<String> release(String type, int id) async => _message(
      await _api.post('/staff/work/release', body: {'type': type, 'id': id}));

  Future<String> addShiftNote({String? done, String? pending}) async =>
      _message(await _api.post('/staff/shift-notes', body: {
        if (done != null && done.trim().isNotEmpty) 'done': done.trim(),
        if (pending != null && pending.trim().isNotEmpty)
          'pending': pending.trim(),
      }));

  Future<List<StaffSearchResult>> search(String query) async {
    final data = await _api.get('/staff/search', query: {'q': query});
    return _maps(data['data']).map(StaffSearchResult.fromJson).toList();
  }

  /// مع chatId أو supportId: الاسم موضوع مكان {الاسم}.
  Future<List<StaffReplyItem>> replies({int? chatId, int? supportId}) async {
    final data = await _api.get('/staff/replies', query: {
      if (chatId != null) 'chat': '$chatId',
      if (supportId != null) 'support': '$supportId',
    });
    return _maps(data['data']).map(StaffReplyItem.fromJson).toList();
  }

  Future<String> addReply(String title, String body) async => _message(
      await _api.post('/staff/replies', body: {'title': title, 'body': body}));

  Future<String> deleteReply(int id) async =>
      _message(await _api.delete('/staff/replies/$id'));

  Future<StaffGuide> guide() async {
    final data = await _api.get('/staff/guide');
    final sections = data['sections'] is Map
        ? (data['sections'] as Map)
            .map((k, v) => MapEntry(k.toString(), v.toString()))
        : <String, String>{};
    return StaffGuide(
      items: _maps(data['data']).map(StaffGuideItem.fromJson).toList(),
      sections: sections,
      canEdit: data['can_edit'] == true,
    );
  }

  Future<String> saveGuide(
      {int? id,
      required String title,
      String? section,
      required String steps}) async {
    final body = {'title': title, 'section': section, 'steps': steps};
    return _message(id == null
        ? await _api.post('/staff/guide', body: body)
        : await _api.put('/staff/guide/$id', body: body));
  }

  Future<String> deleteGuide(int id) async =>
      _message(await _api.delete('/staff/guide/$id'));
}
