import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/services/storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';
import '../../auth/auth_widgets.dart';
import '../products/product_form_screen.dart' show XFileImage;

/// معالج تسجيل متجر الأسرة (بعد إنشاء الحساب) أو تعديل بيانات متجر مرفوض وإعادة إرساله.
/// الخطوات: الهوية (الاسم والشعار والغلاف) ← التواصل (واتساب والمدينة) ← الحكاية والنبذة.
/// عند الإرسال يدخل المتجر طابور اعتماد الأدمن ويصله إشعار.
/// مرتبط بـ: FamilyRepository.createStore/updateStore، المشغلات guard_family_*.
class StoreSetupScreen extends StatefulWidget {
  const StoreSetupScreen({super.key});

  @override
  State<StoreSetupScreen> createState() => _StoreSetupScreenState();
}

class _StoreSetupScreenState extends State<StoreSetupScreen> {
  late final _existing = Provider.of<SessionController>(context, listen: false).myFamily;
  late final _profile = Provider.of<SessionController>(context, listen: false).profile;
  final _forms = [GlobalKey<FormState>(), GlobalKey<FormState>(), GlobalKey<FormState>()];
  late final _name = TextEditingController(text: _existing?.storeName);
  late final _whatsapp = TextEditingController(text: _existing?.whatsappNumber ?? _profile?.phone);
  late final _bio = TextEditingController(text: _existing?.bio);
  late final _story = TextEditingController(text: _existing?.story);
  late int? _city = _existing?.cityId ?? _profile?.cityId;
  XFile? _avatar;
  XFile? _cover;
  int _step = 0;

  Future<void> _submit() async {
    if (!_forms[_step].currentState!.validate()) return;
    try {
      final avatarUrl = _avatar == null ? _existing?.avatarUrl : await StorageService.uploadPublic('family-media', _avatar!);
      final coverUrl = _cover == null ? _existing?.coverUrl : await StorageService.uploadPublic('family-media', _cover!);
      final whatsapp = Validators.normalizePhone(_whatsapp.text);
      if (_existing == null) {
        await Repos.family.createStore(
          storeName: _name.text,
          whatsapp: whatsapp,
          cityId: _city!,
          bio: _bio.text.trim(),
          story: _story.text.trim(),
          avatarUrl: avatarUrl,
          coverUrl: coverUrl,
        );
      } else {
        await Repos.family.updateStore(_existing.id, {
          'store_name': _name.text.trim(),
          'whatsapp_number': whatsapp,
          'city_id': _city,
          'bio': _bio.text.trim(),
          'story': _story.text.trim(),
          'avatar_url': avatarUrl,
          'cover_url': coverUrl,
        });
      }
      if (!mounted) return;
      await Provider.of<SessionController>(context, listen: false).refresh();
      if (mounted && context.canPop()) context.pop();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  void _next() {
    if (!_forms[_step].currentState!.validate()) return;
    setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    return Scaffold(
      appBar: AppBar(
        title: Text(_existing == null ? 'إعداد متجرك' : 'تعديل بيانات المتجر'),
        actions: [if (_existing == null) TextButton(onPressed: session.signOut, child: const Text('خروج'))],
      ),
      body: Stepper(
        currentStep: _step,
        onStepTapped: (i) => i < _step ? setState(() => _step = i) : null,
        controlsBuilder: (context, details) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Row(children: [
            Expanded(
              child: _step == 2
                  ? BusyButton(label: _existing == null ? 'إرسال للمراجعة' : 'إعادة الإرسال', icon: Icons.send_rounded, onPressed: _submit)
                  : FilledButton(onPressed: _next, child: const Text('التالي')),
            ),
            if (_step > 0) ...[
              const SizedBox(width: 10),
              TextButton(onPressed: () => setState(() => _step--), child: const Text('رجوع')),
            ],
          ]),
        ),
        steps: [
          Step(
            title: const Text('هوية المتجر'),
            isActive: _step >= 0,
            state: _step > 0 ? StepState.complete : StepState.indexed,
            content: Form(
              key: _forms[0],
              child: Column(children: [
                // الغلاف والشعار
                GestureDetector(
                  onTap: () async {
                    final f = await StorageService.pickImage();
                    if (f != null) setState(() => _cover = f);
                  },
                  child: SizedBox(
                    height: 120,
                    child: _cover != null
                        ? ClipRRect(borderRadius: Radii.card, child: Image(image: XFileImage(_cover!), fit: BoxFit.cover, width: double.infinity))
                        : Stack(fit: StackFit.expand, children: [
                            HerfaImage(url: _existing?.coverUrl, tint: AppColors.clay),
                            const Center(child: Chip(avatar: Icon(Icons.add_photo_alternate_outlined, size: 18), label: Text('صورة الغلاف'))),
                          ]),
                  ),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  GestureDetector(
                    onTap: () async {
                      final f = await StorageService.pickImage();
                      if (f != null) setState(() => _avatar = f);
                    },
                    child: _avatar != null
                        ? CircleAvatar(radius: 32, backgroundImage: XFileImage(_avatar!))
                        : Stack(children: [
                            AppAvatar(url: _existing?.avatarUrl, name: _name.text, size: 64),
                            const PositionedDirectional(bottom: 0, end: 0, child: CircleAvatar(radius: 11, child: Icon(Icons.add, size: 14))),
                          ]),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'اسم المتجر', hintText: 'مثال: مطبخ أم سالم'),
                      validator: (v) => (v?.trim().length ?? 0) < 3 ? 'أدخل اسمًا واضحًا' : null,
                    ),
                  ),
                ]),
              ]),
            ),
          ),
          Step(
            title: const Text('التواصل والموقع'),
            isActive: _step >= 1,
            state: _step > 1 ? StepState.complete : StepState.indexed,
            content: Form(
              key: _forms[1],
              child: Column(children: [
                TextFormField(
                  controller: _whatsapp,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'رقم واتساب لاستقبال الطلبات',
                    prefixIcon: Icon(Icons.chat_outlined, color: AppColors.whatsapp),
                    helperText: 'كل طلب يُرسل لهذا الرقم برسالة منسقة',
                  ),
                  validator: Validators.phone,
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  value: _city,
                  decoration: const InputDecoration(labelText: 'المدينة'),
                  items: [for (final c in session.cities) DropdownMenuItem(value: c.id, child: Text(c.name))],
                  onChanged: (v) => setState(() => _city = v),
                  validator: (v) => v == null ? 'اختر المدينة' : null,
                ),
              ]),
            ),
          ),
          Step(
            title: const Text('عن الأسرة'),
            isActive: _step >= 2,
            content: Form(
              key: _forms[2],
              child: Column(children: [
                TextFormField(
                  controller: _bio,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'نبذة قصيرة', hintText: 'ماذا تصنعين/تصنع؟'),
                  validator: (v) => Validators.required(v, 'النبذة'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _story,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'حكاية الأسرة (اختياري)', hintText: 'كيف بدأتم؟ ما الذي يميز صنعتكم؟'),
                ),
                const SizedBox(height: 8),
                Text('تراجع الإدارة بيانات المتجر قبل ظهوره للعملاء، ويصلك إشعار بالنتيجة.', style: context.text.bodySmall),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
