import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/herfa_motifs.dart';
import '../../../core/widgets/tilt_card.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/models/enums.dart';
import '../../../data/repositories/repos.dart';

/// بطاقة الإعلانات والعروض أعلى الصفحة الرئيسية (Carousel).
///
/// المواصفات:
///  - عرض الشاشة ناقص الهوامش، نسبة ≈ 16:9، زوايا 22
///  - صورة + تدرج داكن من الأسفل + عنوان (سطران) + نص فرعي + شارة
///  - شارة "إعلان" للإعلانات المدفوعة من الأسر (شفافية)
///  - تمرير تلقائي كل 5 ثوانٍ يتوقف عند لمس المستخدم
///  - إمالة ثلاثية خفيفة عند اللمس + عداد تنازلي اختياري
///  - مؤشر صفحات بخطوط رفيعة، وتسجيل المشاهدة والنقرة (track_ad_event)
/// مرتبط بـ: جدول ads، MarketingRepository، الصفحة الرئيسية.
class AdsCarousel extends StatefulWidget {
  const AdsCarousel({super.key, required this.ads});
  final List<AdBanner> ads;

  @override
  State<AdsCarousel> createState() => _AdsCarouselState();
}

class _AdsCarouselState extends State<AdsCarousel> {
  final _controller = PageController(viewportFraction: .90);
  final _viewed = <String>{};
  Timer? _auto;
  int _page = 0;
  bool _touching = false;

  @override
  void initState() {
    super.initState();
    _trackView(0);
    _auto = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_touching || !mounted || widget.ads.length < 2 || !_controller.hasClients) return;
      _controller.animateToPage((_page + 1) % widget.ads.length, duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
    });
  }

  /// تسجيل مشاهدة مرة واحدة لكل إعلان في هذه الجلسة
  void _trackView(int i) {
    if (i >= widget.ads.length) return;
    final ad = widget.ads[i];
    if (_viewed.add(ad.id)) Repos.marketing.trackAd(ad.id, 'view').ignore();
  }

  /// فتح الوجهة حسب نوع الإعلان
  void _open(AdBanner ad) {
    Repos.marketing.trackAd(ad.id, 'click').ignore();
    switch (ad.adType) {
      case AdType.product when ad.targetId != null:
        context.push('/product/${ad.targetId}');
      case AdType.family when ad.targetId != null || ad.ownerFamilyId != null:
        context.push('/family-store/${ad.targetId ?? ad.ownerFamilyId}');
      case AdType.category when ad.targetId != null:
        context.push('/category/${ad.targetId}');
      case AdType.url when ad.url != null:
        launchUrl(Uri.parse(ad.url!), mode: LaunchMode.inAppBrowserView);
      default:
        context.push('/offers');
    }
  }

  @override
  void dispose() {
    _auto?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Column(children: [
      SizedBox(
        height: (width * .9 - 16) * 9 / 16,
        child: Listener(
          onPointerDown: (_) => _touching = true,
          onPointerUp: (_) => _touching = false,
          onPointerCancel: (_) => _touching = false,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.ads.length,
            onPageChanged: (i) {
              setState(() => _page = i);
              _trackView(i);
            },
            itemBuilder: (_, i) => AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                // البطاقات الجانبية أصغر قليلًا (عمق بصري)
                var delta = 0.0;
                if (_controller.position.haveDimensions) delta = (_controller.page! - i).abs().clamp(0.0, 1.0);
                return Transform.scale(scale: 1 - delta * .06, child: child);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: TiltCard(
                  maxTilt: .08,
                  borderRadius: Radii.banner,
                  child: GestureDetector(onTap: () => _open(widget.ads[i]), child: _AdCard(ad: widget.ads[i], index: i)),
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < widget.ads.length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == _page ? 22 : 8,
            height: 3,
            decoration: BoxDecoration(color: i == _page ? AppColors.terracotta : context.line, borderRadius: Radii.pill),
          ),
      ]),
    ]);
  }
}

class _AdCard extends StatelessWidget {
  const _AdCard({required this.ad, required this.index});
  final AdBanner ad;
  final int index;

  /// ألوان بديلة للإعلانات بدون صورة: تتناوب بين ألوان الهوية
  static const _tints = [AppColors.terracotta, AppColors.indigo, AppColors.clay, AppColors.sage];

  @override
  Widget build(BuildContext context) {
    final tint = _tints[index % _tints.length];
    final hasImage = ad.imageUrl?.isNotEmpty ?? false;
    return ClipRRect(
      borderRadius: Radii.banner,
      child: Stack(fit: StackFit.expand, children: [
        if (hasImage)
          HerfaImage(url: ad.imageUrl, radius: BorderRadius.zero)
        else ...[
          ColoredBox(color: tint),
          Opacity(opacity: .18, child: LatticeBackground(color: Colors.white.withValues(alpha: .6), spacing: 26)),
          PositionedDirectional(
            end: -24,
            bottom: -18,
            child: VesselGlyph(size: 170, color: Colors.white.withValues(alpha: .13)),
          ),
        ],
        // تدرج داكن لقراءة النص
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, AppColors.espresso.withValues(alpha: hasImage ? .82 : .35)],
              stops: const [.30, 1],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (ad.badgeText != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: const BoxDecoration(color: AppColors.saffron, borderRadius: Radii.pill),
                  child: Text(ad.badgeText!, style: context.text.labelMedium?.copyWith(color: AppColors.espresso)),
                ),
              const Spacer(),
              if (ad.isSponsored)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(border: Border.all(color: Colors.white54), borderRadius: Radii.pill),
                  child: Text('إعلان', style: context.text.labelMedium?.copyWith(color: Colors.white, fontSize: 10)),
                ),
            ]),
            const Spacer(),
            Text(ad.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.headlineSmall?.copyWith(color: Colors.white, height: 1.15)),
            if (ad.subtitle != null) ...[
              const SizedBox(height: 4),
              Text(ad.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: Colors.white70)),
            ],
            const SizedBox(height: 10),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: const BoxDecoration(color: Colors.white, borderRadius: Radii.pill),
                child: Text('اطلب الآن', style: context.text.labelMedium?.copyWith(color: AppColors.espresso)),
              ),
              const Spacer(),
              if (ad.showCountdown)
                CountdownText(until: ad.endAt, style: context.text.labelMedium?.copyWith(color: Colors.white)),
            ]),
          ]),
        ),
      ]),
    );
  }
}
