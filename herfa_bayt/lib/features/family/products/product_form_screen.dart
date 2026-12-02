import 'dart:ui' show ImmutableBuffer;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/services/storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/models/enums.dart';
import '../../../data/repositories/family_repository.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';

/// صورة في النموذج: إما رابط مرفوع سابقًا أو ملف جديد لم يُرفع بعد
class _FormImage {
  _FormImage.url(this.url) : file = null;
  _FormImage.file(this.file) : url = null;
  final String? url;
  final XFile? file;
}

/// إضافة / تعديل منتج — الخطوة 1 من دورة مراجعة المنتجات.
///
/// الأسرة ترفع حتى 6 صور (تُضغط على الجهاز)، تختار التصنيف، تدخل السعر والخيارات ومدة التجهيز.
/// عند الحفظ يدخل المنتج طابور المراجعة (pending_review) ويصل إشعار للأدمن.
/// تعديل منتج منشور: يبقى ظاهرًا بنسخته الحالية حتى يعتمد الأدمن التعديل.
/// مرتبط بـ: FamilyRepository.saveProduct، StorageService، المشغلات guard_product_*.
class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.product});
  final Product? product;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Product? _p = widget.product;
  // إذا كان هناك تعديل معلق نعرض القيم المعلقة (آخر ما أرسلته الأسرة)
  late final Map<String, dynamic> _pending = _p?.pendingChanges ?? const {};
  late final _name = TextEditingController(text: _pending['name'] ?? _p?.name);
  late final _desc = TextEditingController(text: _pending['description'] ?? _p?.description);
  late final _price = TextEditingController(text: (_pending['price'] ?? _p?.price)?.toString());
  late final _prep = TextEditingController(text: _pending['prep_time_text'] ?? _p?.prepTimeText);
  late final _stock = TextEditingController(text: _p?.stockQty?.toString());
  late int? _categoryId = (_pending['category_id'] as num?)?.toInt() ?? _p?.categoryId;
  late bool _available = _p?.isAvailable ?? true;
  late final List<_FormImage> _images = [for (final u in _p?.images ?? <String>[]) _FormImage.url(u)];
  late final List<(TextEditingController, TextEditingController)> _variants = [
    for (final v in _p?.variants ?? <ProductVariant>[]) (TextEditingController(text: v.name), TextEditingController(text: v.price.toString())),
  ];
  List<ProductCategory> _cats = [];

  @override
  void initState() {
    super.initState();
    Repos.catalog.categories().then((c) => mounted ? setState(() => _cats = c) : null);
  }

  ProductCategory? get _category => _cats.where((c) => c.id == _categoryId).firstOrNull;

  Future<void> _addImages() async {
    final files = await StorageService.pickImages(limit: 6 - _images.length);
    if (files.isEmpty) return;
    setState(() => _images.addAll(files.map(_FormImage.file)));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_images.isEmpty) {
      Toast.show(context, 'أضف صورة واحدة على الأقل للمنتج', error: true);
      return;
    }
    final familyId = Provider.of<SessionController>(context, listen: false).myFamily!.id;
    try {
      // رفع الصور الجديدة فقط
      final urls = <String>[];
      for (final img in _images) {
        urls.add(img.url ?? await StorageService.uploadPublic('product-images', img.file!));
      }
      await Repos.family.saveProduct(
        familyId,
        ProductDraft(
          id: _p?.id,
          name: _name.text,
          categoryId: _categoryId!,
          price: double.parse(_price.text),
          description: _desc.text,
          prepTimeText: _prep.text,
          stockQty: int.tryParse(_stock.text),
          isAvailable: _available,
          images: urls,
          variants: [
            for (final v in _variants)
              if (v.$1.text.trim().isNotEmpty && double.tryParse(v.$2.text) != null) ProductVariant(name: v.$1.text.trim(), price: double.parse(v.$2.text)),
          ],
        ),
      );
      if (!mounted) return;
      Toast.show(context, _p?.moderationStatus == ModerationStatus.approved ? 'أُرسل التعديل للمراجعة، وتبقى النسخة الحالية ظاهرة' : 'أُرسل المنتج للمراجعة');
      context.pop();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isApprovedEdit = _p?.moderationStatus == ModerationStatus.approved;
    return Scaffold(
      appBar: AppBar(title: Text(_p == null ? 'منتج جديد' : 'تعديل المنتج')),
      body: Form(
        key: _form,
        child: ListView(padding: Insets.screen.copyWith(bottom: 32), children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.info.withValues(alpha: .08), borderRadius: Radii.field),
            child: Row(children: [
              const Icon(Icons.info_outline_rounded, color: AppColors.info, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isApprovedEdit
                      ? 'تعديل الاسم أو السعر أو الوصف أو التصنيف يمر بمراجعة الإدارة، وتبقى النسخة الحالية ظاهرة للعملاء حتى الاعتماد.'
                      : 'يظهر المنتج للعملاء بعد مراجعة الإدارة للصور والسعر والوصف.',
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurface),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 18),

          // ---------- الصور ----------
          Text('الصور (حتى ٦) — الأولى هي الغلاف', style: context.text.titleSmall),
          const SizedBox(height: 10),
          SizedBox(
            height: 96,
            child: ReorderableListView(
              scrollDirection: Axis.horizontal,
              buildDefaultDragHandles: true,
              onReorder: (a, b) => setState(() => _images.insert(b > a ? b - 1 : b, _images.removeAt(a))),
              footer: _images.length >= 6
                  ? null
                  : GestureDetector(
                      onTap: _addImages,
                      child: Container(
                        width: 96,
                        decoration: BoxDecoration(border: Border.all(color: context.line, width: 1.5), borderRadius: Radii.field),
                        child: const Icon(Icons.add_a_photo_outlined, color: AppColors.terracotta),
                      ),
                    ),
              children: [
                for (var i = 0; i < _images.length; i++)
                  Padding(
                    key: ValueKey(_images[i]),
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Stack(children: [
                      SizedBox(
                        width: 96,
                        height: 96,
                        child: _images[i].file != null
                            ? ClipRRect(borderRadius: Radii.field, child: Image(image: XFileImage(_images[i].file!), fit: BoxFit.cover))
                            : HerfaImage(url: _images[i].url, radius: Radii.field),
                      ),
                      PositionedDirectional(
                        top: 4,
                        end: 4,
                        child: GestureDetector(
                          onTap: () => setState(() => _images.removeAt(i)),
                          child: const CircleAvatar(radius: 11, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 14, color: Colors.white)),
                        ),
                      ),
                      if (i == 0)
                        PositionedDirectional(
                          bottom: 4,
                          start: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: const BoxDecoration(color: AppColors.terracotta, borderRadius: Radii.pill),
                            child: const Text('غلاف', style: TextStyle(color: Colors.white, fontSize: 10)),
                          ),
                        ),
                    ]),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ---------- البيانات الأساسية ----------
          TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'اسم المنتج'), validator: (v) => (v?.trim().length ?? 0) < 3 ? 'اسم قصير جدًا' : null),
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            value: _cats.any((c) => c.id == _categoryId) ? _categoryId : null,
            decoration: const InputDecoration(labelText: 'التصنيف'),
            items: [for (final c in _cats) DropdownMenuItem(value: c.id, child: Text(c.name))],
            onChanged: (v) => setState(() => _categoryId = v),
            validator: (v) => v == null ? 'اختر التصنيف' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            decoration: const InputDecoration(labelText: 'السعر الأساسي', suffixText: 'ر.ي'),
            validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'أدخل سعرًا صحيحًا' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(controller: _desc, maxLines: 4, decoration: const InputDecoration(labelText: 'الوصف', hintText: 'المكونات، الحجم، طريقة الحفظ…')),
          const SizedBox(height: 14),
          TextFormField(
            controller: _prep,
            decoration: InputDecoration(
              labelText: 'مدة التجهيز${_category?.requiresPrepTime == true ? ' (إلزامية لهذا التصنيف)' : ''}',
              hintText: 'مثال: يوم واحد، ٣ ساعات',
            ),
            validator: (v) => _category?.requiresPrepTime == true && (v?.trim().isEmpty ?? true) ? 'مدة التجهيز مطلوبة لهذا التصنيف' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _stock,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'الكمية المتوفرة (اختياري)', helperText: 'اتركها فارغة إذا كان المنتج يُجهّز حسب الطلب'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('متوفر للطلب'),
            value: _available,
            onChanged: (v) => setState(() => _available = v),
          ),

          // ---------- الخيارات ----------
          const SizedBox(height: 8),
          Row(children: [
            Text('الخيارات (حجم، نكهة، لون)', style: context.text.titleSmall),
            const Spacer(),
            TextButton.icon(
              onPressed: () => setState(() => _variants.add((TextEditingController(), TextEditingController()))),
              icon: const Icon(Icons.add_rounded),
              label: const Text('إضافة'),
            ),
          ]),
          for (var i = 0; i < _variants.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                Expanded(flex: 3, child: TextField(controller: _variants[i].$1, decoration: const InputDecoration(hintText: 'مثال: صحن كبير', isDense: true))),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _variants[i].$2,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(hintText: 'السعر', isDense: true),
                  ),
                ),
                IconButton(onPressed: () => setState(() => _variants.removeAt(i)), icon: const Icon(Icons.remove_circle_outline, color: AppColors.error)),
              ]),
            ),
          const SizedBox(height: 20),
          BusyButton(label: _p == null ? 'إرسال للمراجعة' : 'حفظ وإرسال للمراجعة', icon: Icons.send_rounded, onPressed: _save),
        ]),
      ),
    );
  }
}

/// عرض صورة XFile محلية قبل رفعها (يعمل على الجوال والويب)
class XFileImage extends ImageProvider<XFileImage> {
  const XFileImage(this.file);
  final XFile file;

  @override
  Future<XFileImage> obtainKey(ImageConfiguration configuration) async => this;

  @override
  ImageStreamCompleter loadImage(XFileImage key, ImageDecoderCallback decode) => OneFrameImageStreamCompleter(_load(decode));

  Future<ImageInfo> _load(ImageDecoderCallback decode) async {
    final bytes = await file.readAsBytes();
    final codec = await decode(await ImmutableBuffer.fromUint8List(bytes));
    final frame = await codec.getNextFrame();
    return ImageInfo(image: frame.image);
  }

  @override
  bool operator ==(Object other) => other is XFileImage && other.file.path == file.path;

  @override
  int get hashCode => file.path.hashCode;
}
