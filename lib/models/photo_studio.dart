import 'dart:convert';
import 'dart:typed_data';

/// خلفية في استوديو الصور مع معاينة الصورة عليها (JPEG صغيرة من السيرفر).
class PhotoStudioScene {
  final String key;
  final String label;
  final Uint8List preview;

  PhotoStudioScene(
      {required this.key, required this.label, required this.preview});

  factory PhotoStudioScene.fromJson(Map<String, dynamic> json) {
    final raw = json['preview']?.toString() ?? '';
    final comma = raw.indexOf(',');
    Uint8List bytes;
    try {
      bytes = base64Decode(comma >= 0 ? raw.substring(comma + 1) : raw);
    } on FormatException {
      bytes = Uint8List(0);
    }
    return PhotoStudioScene(
      key: json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      preview: bytes,
    );
  }
}

class PhotoStudioPreview {
  final List<PhotoStudioScene> scenes;

  /// الصورة محسّنة سابقاً، فيقدر البائع يرجع للأصل
  final bool canRestore;

  PhotoStudioPreview({required this.scenes, required this.canRestore});

  factory PhotoStudioPreview.fromJson(Map<String, dynamic> json) {
    final list = json['scenes'];
    return PhotoStudioPreview(
      scenes: list is List
          ? list
              .whereType<Map>()
              .map((e) =>
                  PhotoStudioScene.fromJson(Map<String, dynamic>.from(e)))
              .where((s) => s.key.isNotEmpty && s.preview.isNotEmpty)
              .toList()
          : [],
      canRestore: json['can_restore'] == true,
    );
  }
}
