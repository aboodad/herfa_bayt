import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// اختيار الصور ورفعها إلى Supabase Storage.
///
/// الصورة تُضغط على الجهاز قبل الرفع (imageQuality + maxWidth) لتقليل استهلاك البيانات.
/// المسار دائمًا: <معرف المستخدم>/<وقت الرفع>.jpg ليتوافق مع سياسات 004_storage.sql.
/// مرتبط بـ: إضافة منتج، إعدادات المتجر، الإعلانات، التقييم، صور المحادثة.
class StorageService {
  StorageService._();
  static final _picker = ImagePicker();
  static SupabaseClient get _db => Supabase.instance.client;

  /// فتح المعرض (أو الكاميرا) لاختيار صورة واحدة مضغوطة
  static Future<XFile?> pickImage({bool camera = false}) => _picker.pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        imageQuality: 75,
        maxWidth: 1600,
      );

  /// اختيار عدة صور (لمعرض المنتج)
  static Future<List<XFile>> pickImages({int limit = 6}) async {
    final files = await _picker.pickMultiImage(imageQuality: 75, maxWidth: 1600, limit: limit);
    return files.take(limit).toList();
  }

  /// رفع صورة إلى مجلد عام وإرجاع رابطها العام
  /// bucket: product-images | family-media | ad-images | review-images | avatars
  static Future<String> uploadPublic(String bucket, XFile file) async {
    final uid = _db.auth.currentUser!.id;
    final path = '$uid/${DateTime.now().millisecondsSinceEpoch}.${_ext(file)}';
    await _db.storage.from(bucket).uploadBinary(
          path,
          await file.readAsBytes(),
          fileOptions: FileOptions(contentType: _mime(file), upsert: true),
        );
    return _db.storage.from(bucket).getPublicUrl(path);
  }

  /// رفع صورة محادثة إلى المجلد الخاص chat-media وإرجاع المسار (وليس رابطًا عامًا)
  static Future<String> uploadChatMedia(String conversationId, XFile file) async {
    final uid = _db.auth.currentUser!.id;
    final path = '$conversationId/$uid/${DateTime.now().millisecondsSinceEpoch}.${_ext(file)}';
    await _db.storage.from('chat-media').uploadBinary(
          path,
          await file.readAsBytes(),
          fileOptions: FileOptions(contentType: _mime(file)),
        );
    return path;
  }

  /// رابط مؤقت (ساعة) لعرض صورة محادثة خاصة
  static Future<String> signedChatUrl(String path) => _db.storage.from('chat-media').createSignedUrl(path, 3600);

  static String _ext(XFile f) {
    final name = f.name.toLowerCase();
    if (name.endsWith('.png')) return 'png';
    if (name.endsWith('.webp')) return 'webp';
    return 'jpg';
  }

  static String _mime(XFile f) => switch (_ext(f)) { 'png' => 'image/png', 'webp' => 'image/webp', _ => 'image/jpeg' };
}
