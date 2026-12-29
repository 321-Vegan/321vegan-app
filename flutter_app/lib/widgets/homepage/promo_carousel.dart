// import 'dart:async'; // auto-scroll disabled

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/widgets/b12/b12_reminder_settings_modal.dart';
import '../../models/seasonal_theme.dart';
import '../../pages/app_pages/Partners/partners_page.dart';
import '../../pages/app_pages/home.dart';
import '../../services/b12_reminder_service.dart';
import '../../services/veganuary_launch.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';
import '../shared/page_dots_indicator.dart';

/// One slide of the Dashboard news carousel.
class PromoSlide {
  final String title;
  final String subtitle;

  /// Opened by the "Voir plus" button. Ignored when [page] is set; hides
  /// the button when both are null.
  final String? url;

  /// Page pushed by the "Voir plus" button; takes precedence over [url].
  final Widget Function()? page;

  /// Presents [page] with `showModalBottomSheet` instead of pushing it as a
  /// full route (e.g. [B12ReminderSettingsModal]).
  final bool pageIsBottomSheet;

  /// Custom action for the "Voir plus" button (e.g. switching home tab);
  /// takes precedence over [page] and [url].
  final void Function(BuildContext context)? onTap;

  /// "Voir plus" when null.
  final String? buttonLabel;

  /// Falls back to a generic icon-in-circle placeholder when null.
  final String? image;

  /// Resolved once when the carousel mounts; when it completes with `true`
  /// the slide is dropped (e.g. the B12 slide once a reminder is set up).
  final Future<bool> Function()? hidden;

  PromoSlide({
    required this.title,
    required this.subtitle,
    this.url,
    this.page,
    this.pageIsBottomSheet = false,
    this.onTap,
    this.buttonLabel,
    this.image,
    this.hidden,
  });
}

/// Static content until the real news source is wired. A getter: read when
/// the carousel mounts, and again on [VeganuaryLaunch.changes].
List<PromoSlide> get _promoSlides => [
  if (VeganuaryLaunch.isOpen.value)
    PromoSlide(
      title: l10n.courseName,
      subtitle: l10n.promoCourseOpen,
      hidden: () async => VeganuaryLaunch.awaitsTranslation,
      image: 'lib/assets/images/characters/avocado.webp',
      onTap: (context) => MyHomePage.of(context)?.goToVeganuaryTab(),
      buttonLabel: l10n.promoCourseButton,
    )
  else
    PromoSlide(
      title: l10n.courseName,
      subtitle: l10n.promoCourse,
      hidden: () async => VeganuaryLaunch.awaitsTranslation,
      image: 'lib/assets/images/characters/avocado.webp',
    ),
  PromoSlide(
    title: l10n.promoMapTitle,
    subtitle: l10n.promoMap,
    image: 'lib/assets/images/stat-cards/co2.webp',
    onTap: (context) => MyHomePage.of(context)?.goToMapTab(),
    buttonLabel: l10n.promoMapButton,
  ),
  PromoSlide(
      title: l10n.partnersTitle,
      subtitle: l10n.promoPartners,
      image: 'lib/assets/images/characters/tomatoes.webp',
      page: () => const PartnersPage(),
      buttonLabel: l10n.promoPartnersButton),
  PromoSlide(
    title: l10n.promoB12Title,
    subtitle: l10n.promoB12,
    page: () => const B12ReminderSettingsModal(),
    pageIsBottomSheet: true,
    image: 'lib/assets/images/characters/avocado.webp',
    buttonLabel: l10n.promoB12Button,
    hidden: () async => (await B12ReminderService.getSettings()).enabled,
  ),
  PromoSlide(
    title: l10n.shopThanks,
    subtitle: l10n.promoThanks,
    image: 'lib/assets/images/characters/radish.webp',
  ),
];

/// Swipeable news carousel at the top of the Dashboard (static content).
class PromoCarousel extends StatefulWidget {
  final List<PromoSlide>? slides;

  const PromoCarousel({super.key, this.slides});

  @override
  State<PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<PromoCarousel> {
  // Auto-scroll disabled — kept here in case we want it back.
  // static const _autoScrollInterval = Duration(seconds: 5);
  // Timer? _autoScrollTimer;

  final PageController _controller = PageController();
  int _page = 0;
  bool _isWrappingToStart = false;

  /// Null until the per-slide [PromoSlide.hidden] checks have resolved;
  /// the carousel stays empty until then to avoid showing a slide that is
  /// about to be filtered out.
  List<PromoSlide>? _slides;

  List<PromoSlide> get _sourceSlides => widget.slides ?? _promoSlides;

  @override
  void initState() {
    super.initState();
    _resolveSlides();
    // The course opening while the app is open, or the language changing
    VeganuaryLaunch.changes.addListener(_resolveSlides);
  }

  Future<void> _resolveSlides() async {
    final source = _sourceSlides;
    final hiddenFlags = await Future.wait([
      for (final slide in source) slide.hidden?.call() ?? Future.value(false),
    ]);
    if (!mounted) return;
    setState(() {
      _slides = [
        for (var i = 0; i < source.length; i++)
          if (!hiddenFlags[i]) source[i],
      ];
    });
  }

  //
  //   _startAutoScroll();
  // }
  //
  // void _startAutoScroll() {
  //   _autoScrollTimer?.cancel();
  //   if (_slides.length <= 1) return;
  //   _autoScrollTimer = Timer.periodic(_autoScrollInterval, (_) {
  //     if (!mounted || !_controller.hasClients) return;
  //     final nextPage = (_page + 1) % _slides.length;
  //     _controller.animateToPage(
  //       nextPage,
  //       duration: const Duration(milliseconds: 400),
  //       curve: Curves.easeInOut,
  //     );
  //   });
  // }

  @override
  void dispose() {
    // _autoScrollTimer?.cancel();
    VeganuaryLaunch.changes.removeListener(_resolveSlides);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = _slides;
    if (slides == null || slides.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        SizedBox(
          height: 396.h,
          child: _buildPageView(slides),
        ),
        SizedBox(height: 20.h),
        PageDotsIndicator(
          count: slides.length,
          currentIndex: _page,
          activeColor: Theme.of(context).colorScheme.primary,
        ),
      ],
    );
  }

  Widget _buildPageView(List<PromoSlide> slides) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        final isLastPage = _page == slides.length - 1;
        if (!isLastPage || _isWrappingToStart) return false;

        // OverscrollNotification only fires under Android's clamping
        // physics; iOS rubber-bands instead, so detect that via the
        // metrics diff (pixels exceeding maxScrollExtent).
        final metrics = notification.metrics;
        final overscroll = notification is OverscrollNotification
            ? notification.overscroll
            : metrics.pixels - metrics.maxScrollExtent;

        if (overscroll > 8) {
          _isWrappingToStart = true;
          _controller
              .animateToPage(
                0,
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeInOut,
              )
              .then((_) => _isWrappingToStart = false);
        }
        return false;
      },
      child: PageView.builder(
        controller: _controller,
        itemCount: slides.length,
        onPageChanged: (page) {
          setState(() => _page = page);
          // _startAutoScroll();
        },
        itemBuilder: (context, index) => _PromoCard(slide: slides[index]),
      ),
    );
  }
}

class _PromoCard extends StatelessWidget {
  final PromoSlide slide;

  const _PromoCard({required this.slide});

  Future<void> _handleButtonTap(BuildContext context) async {
    final onTap = slide.onTap;
    if (onTap != null) {
      onTap(context);
      return;
    }
    final page = slide.page;
    if (page != null) {
      if (slide.pageIsBottomSheet) {
        await showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => page(),
        );
      } else {
        Navigator.push(context, MaterialPageRoute(builder: (_) => page()));
      }
      return;
    }
    final url = slide.url;
    if (url == null) return;
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.linkFailed),
          backgroundColor: kSemanticError,
        ),
      );
    }
  }

  bool get _hasButton =>
      slide.url != null || slide.page != null || slide.onTap != null;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final season = Theme.of(context).extension<SeasonalTheme>()?.season;
    final isWinter = season == Season.winter;
    final card = Container(
      margin: EdgeInsets.symmetric(horizontal: 4.w),
      padding: EdgeInsets.symmetric(horizontal: 45.w, vertical: 60.h),
      decoration: ShapeDecoration(
        color: primary,
        shape: squircleBorder(radius: 80.r),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  slide.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 68.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Baloo',
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  slide.subtitle,
                  // The card's height leaves room for one line above a button
                  maxLines: _hasButton ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 40.sp,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                if (_hasButton) ...[
                  SizedBox(height: 20.h),
                  ElevatedButton(
                    onPressed: () => _handleButtonTap(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kAccentYellow,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: EdgeInsets.symmetric(
                          horizontal: 36.w, vertical: 14.h),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      slide.buttonLabel ?? l10n.commonSeeMore,
                      style: TextStyle(
                          fontSize: 40.sp, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: 30.w),
          if (slide.image != null)
            Image.asset(
              slide.image!,
              width: 240.w,
              height: 240.w,
              fit: BoxFit.contain,
            )
          else
            Container(
              width: 200.w,
              height: 200.w,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.eco, color: Colors.white, size: 100.sp),
            ),
        ],
      ),
    );

    if (isWinter) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          card,
          Positioned(
            top: -20.h,
            right: 18.w,
            child: IgnorePointer(
              child: ClipPath(
                clipper: ShapeBorderClipper(
                  shape: squircleBorderOnly(topRight: 80.r),
                ),
                child: Image.asset(
                  'lib/assets/themes/ice_2.webp',
                  width: 900.w,
                  fit: BoxFit.fitWidth,
                  alignment: Alignment.topRight,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return card;
  }
}
