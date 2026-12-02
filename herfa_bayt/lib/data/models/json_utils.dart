/// دوال صغيرة لقراءة القيم القادمة من Supabase بأمان (قد تأتي null أو بأنواع مختلفة).
/// مرتبط بـ: كل ملفات النماذج (models).
typedef Json = Map<String, dynamic>;

double asDouble(dynamic v, [double fallback = 0]) {
  if (v == null) return fallback;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? fallback;
}

int asInt(dynamic v, [int fallback = 0]) {
  if (v == null) return fallback;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? fallback;
}

int? asIntOrNull(dynamic v) => v == null ? null : asInt(v);

DateTime? asDate(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

Json? asJson(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : null;

List<Json> asJsonList(dynamic v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Json>[];
