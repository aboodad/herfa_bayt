import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/services/storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';
import '../../auth/auth_widgets.dart';

/// تعديل الاسم والجوال والمدينة والصورة الشخصية (جدول profiles + مجلد avatars).
/// المدينة تُستخدم لعرض الإعلانات الموجهة لمدينة المستخدم.
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _form = GlobalKey<FormState>();
  late final _p = Provider.of<SessionController>(context, listen: false).profile;
  late final _name = TextEditingController(text: _p?.fullName);
  late final _phone = TextEditingController(text: _p?.phone);
  late int? _city = _p?.cityId;
  String? _avatar;

  Future<void> _pickAvatar() async {
    final f = await StorageService.pickImage();
    if (f == null) return;
    try {
      final url = await StorageService.uploadPublic('avatars', f);
      setState(() => _avatar = url);
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    try {
      await Repos.auth.updateMyProfile(
        fullName: _name.text,
        phone: Validators.normalizePhone(_phone.text),
        cityId: _city,
        avatarUrl: _avatar,
      );
      if (!mounted) return;
      await Provider.of<SessionController>(context, listen: false).refresh();
      if (mounted) {
        Toast.show(context, 'تم الحفظ');
        context.pop();
      }
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cities = Provider.of<SessionController>(context, listen: false).cities;
    return Scaffold(
      appBar: AppBar(title: const Text('الملف الشخصي')),
      body: Form(
        key: _form,
        child: ListView(padding: Insets.screen.copyWith(top: 12), children: [
          Center(
            child: GestureDetector(
              onTap: _pickAvatar,
              child: Stack(children: [
                AppAvatar(url: _avatar ?? _p?.avatarUrl, name: _p?.displayName ?? '', size: 96),
                PositionedDirectional(
                  bottom: 0,
                  end: 0,
                  child: CircleAvatar(radius: 16, backgroundColor: context.colors.primary, child: const Icon(Icons.camera_alt_outlined, size: 16, color: Colors.white)),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 24),
          TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'الاسم'), validator: (v) => Validators.required(v, 'الاسم')),
          const SizedBox(height: 14),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'الجوال'),
            validator: Validators.phone,
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            value: _city,
            decoration: const InputDecoration(labelText: 'المدينة'),
            items: [for (final c in cities) DropdownMenuItem(value: c.id, child: Text(c.name))],
            onChanged: (v) => setState(() => _city = v),
          ),
          const SizedBox(height: 24),
          BusyButton(label: 'حفظ', onPressed: _save),
        ]),
      ),
    );
  }
}
