import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/services/storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/order_models.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';

/// تقييم منتجات طلب مكتمل (نجوم + تعليق + صورة اختيارية).
/// متاح فقط بعد اكتمال الطلب وللحساب الموثق (تتحقق الدالة submit_review في الخادم).
/// بعد الحفظ يُعاد حساب متوسط تقييم المنتج والأسرة تلقائيًا (المشغل reviews_refresh).
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.orderId});
  final String orderId;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final Future<Order?> _future = Repos.orders.orderById(widget.orderId);
  final _ratings = <String, int>{};
  final _comments = <String, TextEditingController>{};
  final _images = <String, XFile>{};

  Future<void> _submit(Order o) async {
    final items = o.items.where((i) => i.productId != null && !o.reviewedProductIds.contains(i.productId) && (_ratings[i.productId] ?? 0) > 0);
    if (items.isEmpty) {
      Toast.show(context, 'اختر عدد النجوم لمنتج واحد على الأقل', error: true);
      return;
    }
    try {
      for (final i in items) {
        final img = _images[i.productId];
        await Repos.orders.submitReview(
          orderId: o.id,
          productId: i.productId!,
          rating: _ratings[i.productId]!,
          comment: _comments[i.productId]?.text.trim(),
          imageUrl: img == null ? null : await StorageService.uploadPublic('review-images', img),
        );
      }
      if (!mounted) return;
      Toast.show(context, 'شكرًا لتقييمك');
      context.pop();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<SessionController>().isGuest) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(title: 'وثّق حسابك أولًا', message: 'التقييمات متاحة للحسابات الموثقة', actionLabel: 'توثيق الحساب', onAction: () => context.push('/upgrade')),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('قيّم طلبك')),
      body: AsyncView<Order?>(
        future: _future,
        builder: (o) {
          if (o == null) return const EmptyState(title: 'الطلب غير موجود');
          final items = o.items.where((i) => i.productId != null && !o.reviewedProductIds.contains(i.productId)).toList();
          if (items.isEmpty) return const EmptyState(title: 'قيّمت كل منتجات هذا الطلب');
          return ListView(padding: Insets.screen.copyWith(bottom: 24), children: [
            for (final i in items) ...[
              const SizedBox(height: 16),
              Text(i.productName, style: context.text.titleMedium),
              const SizedBox(height: 8),
              RatingStars(value: (_ratings[i.productId] ?? 0).toDouble(), size: 34, onChanged: (v) => setState(() => _ratings[i.productId!] = v)),
              const SizedBox(height: 10),
              TextField(
                controller: _comments.putIfAbsent(i.productId!, TextEditingController.new),
                maxLines: 2,
                decoration: const InputDecoration(hintText: 'ما الذي أعجبك؟ (اختياري)'),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () async {
                    final f = await StorageService.pickImage();
                    if (f != null) setState(() => _images[i.productId!] = f);
                  },
                  icon: Icon(_images.containsKey(i.productId) ? Icons.check_circle_rounded : Icons.add_a_photo_outlined),
                  label: Text(_images.containsKey(i.productId) ? 'أُرفقت صورة' : 'أضف صورة'),
                ),
              ),
              Divider(color: context.line),
            ],
            const SizedBox(height: 16),
            BusyButton(label: 'إرسال التقييم', onPressed: () => _submit(o)),
          ]);
        },
      ),
    );
  }
}
