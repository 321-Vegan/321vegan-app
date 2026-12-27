import 'package:cached_network_image/cached_network_image.dart';
import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../helpers/external_links.dart';
import '../../helpers/image_capture.dart';
import '../../helpers/veganuary_images.dart';
import '../../models/b12_reminder_settings.dart';
import '../../models/partners/partners.dart';
import '../../models/veganuary/veganuary_content.dart';
import '../../models/veganuary/veganuary_rat.dart';
import '../../pages/app_pages/Partners/partners_page.dart';
import '../../pages/app_pages/Profile/b12_info_page.dart';
import '../../pages/app_pages/Profile/subscription_page.dart';
import '../../pages/app_pages/Scan/product_search_page.dart';
import '../../pages/app_pages/Vegandex/vegandex_page.dart';
import '../../services/api_service.dart';
import '../../services/b12_reminder_service.dart';
import '../../services/subscription_service.dart';
import '../../services/veganuary_service.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';
import '../../themes/app_spacing.dart';
import '../../themes/app_text_styles.dart';
import '../b12/b12_reminder_settings_modal.dart';
import '../homepage/solidarity_shops_section.dart';
import '../shared/animated_reveal.dart';
import '../shared/app_background.dart';
import '../shared/attention_pulse.dart';
import '../shared/app_button.dart';
import '../shared/app_card.dart';
import '../shared/bottom_sheet_shell.dart';
import '../shared/info_box.dart';
import '../shared/sheet_option_tile.dart';
import '../shared/tag_chip.dart';
import 'veganuary_certificate.dart';
import 'veganuary_downloads.dart';
import 'veganuary_rat_box.dart';
import 'veganuary_rat_parcel.dart';
import 'veganuary_rat_unlock.dart';
import 'veganuary_story_share.dart';

/// Pages of a Veganuary day: one view per kind of step, shown by
/// VeganuaryDayPage between its progress bar and its button.

TextStyle get _bodyStyle => AppTextStyles.bodyRegular15.copyWith(
      color: Colors.grey[700],
      height: 1.4,
    );

/// The page's kind ("Idée reçue"...), at the left right above its title.
List<Widget> _tagAbove(Widget? tag) => tag == null
    ? const []
    : [
        Align(alignment: AlignmentDirectional.centerStart, child: tag),
        SizedBox(height: 24.h),
      ];

/// `[1]`: the first source of the page.
final _sourceRef = RegExp(r'\[\d+\]');

/// The sources of the page around, for its `[1]` references to open them.
class _SourcesScope extends InheritedWidget {
  final List<VeganuarySource> sources;

  const _SourcesScope({required this.sources, required super.child});

  static List<VeganuarySource> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SourcesScope>()?.sources ??
      const [];

  @override
  bool updateShouldNotify(_SourcesScope oldWidget) =>
      sources != oldWidget.sources;
}

/// What a day's app links need from the day page: leaving it for another
/// tab of the app. Not in the bottom sheets of grid cards (another route).
class VeganuaryLinkScope extends InheritedWidget {
  /// Leaves the day for the map tab, on a layer ('shops' or
  /// 'restaurants'); null when there are no tabs to go to.
  final ValueChanged<String>? onOpenMap;

  /// Leaves the day for the Scan tab, looking up a barcode if not null;
  /// null when there are no tabs to go to.
  final ValueChanged<String?>? onOpenScan;

  const VeganuaryLinkScope({
    super.key,
    required this.onOpenMap,
    required this.onOpenScan,
    required super.child,
  });

  static VeganuaryLinkScope? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<VeganuaryLinkScope>();

  static ValueChanged<String>? openMapOf(BuildContext context) =>
      _of(context)?.onOpenMap;

  static ValueChanged<String?>? openScanOf(BuildContext context) =>
      _of(context)?.onOpenScan;

  @override
  bool updateShouldNotify(VeganuaryLinkScope oldWidget) =>
      onOpenMap != oldWidget.onOpenMap || onOpenScan != oldWidget.onOpenScan;
}

/// [text] with its `**…**` parts in bold, and its `[1]`-like references
/// to the page's sources highlighted, each opening its source.
class VeganuaryRichText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextAlign textAlign;

  const VeganuaryRichText(
    this.text, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
  });

  @override
  Widget build(BuildContext context) {
    final base = style ?? _bodyStyle;
    final parts = text.split('**');
    final refStyle = base.copyWith(
      fontWeight: FontWeight.bold,
      color: Theme.of(context).colorScheme.primary,
    );
    final sources = _SourcesScope.of(context);
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          // Odd parts were between two `**`
          for (int i = 0; i < parts.length; i++)
            if (parts[i].isNotEmpty)
              TextSpan(
                style: i.isOdd
                    ? const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: kTextPrimary,
                      )
                    : null,
                children: _withSourceRefs(context, parts[i], refStyle, sources),
              ),
        ],
      ),
      textAlign: textAlign,
    );
  }

  static List<InlineSpan> _withSourceRefs(
    BuildContext context,
    String text,
    TextStyle refStyle,
    List<VeganuarySource> sources,
  ) {
    final spans = <InlineSpan>[];
    text.splitMapJoin(
      _sourceRef,
      onMatch: (match) {
        final ref = match[0]!;
        final n = int.parse(ref.substring(1, ref.length - 1));
        if (n < 1 || n > sources.length) {
          spans.add(TextSpan(text: ref, style: refStyle));
          return '';
        }
        final source = sources[n - 1];
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: Semantics(
            link: true,
            label: 'Source $n : ${source.label}',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => openExternalUrl(context, Uri.parse(source.url)),
              child: Text(ref, style: refStyle),
            ),
          ),
        ));
        return '';
      },
      onNonMatch: (part) {
        if (part.isNotEmpty) spans.add(TextSpan(text: part));
        return '';
      },
    );
    return spans;
  }
}

/// Image of the content: an app asset, a path in the storage bucket or a
/// URL (see veganuary_images.dart).
class VeganuaryImage extends StatelessWidget {
  final String src;
  final double? height;
  final double width;
  final BoxFit fit;

  const VeganuaryImage(
    this.src, {
    super.key,
    this.height,
    this.width = double.infinity,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final url = veganuaryImageUrl(src);
    if (url != null) {
      return CachedNetworkImage(
        imageUrl: url,
        cacheManager: veganuaryImageCache,
        height: height,
        width: width,
        fit: fit,
        // A grey box for a photo; nothing for a cut-out illustration, nor
        // a box of another height: the image comes centered on it while
        // fading in, then jumps when it goes
        placeholder: (context, url) => fit == BoxFit.contain
            ? SizedBox(height: height)
            : Container(height: height ?? 450.h, color: kBorderDefault),
        errorWidget: (context, url, error) => const SizedBox.shrink(),
      );
    }
    return Image.asset(
      src,
      height: height,
      width: width,
      fit: fit,
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    );
  }
}

/// Scrolls when longer than the screen, centered vertically otherwise.
class _CenteredScroll extends StatelessWidget {
  final Widget child;

  const _CenteredScroll({required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontal, vertical: 48.h),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - 96.h),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class VeganuaryInfoView extends StatelessWidget {
  final VeganuaryInfo info;

  /// Grid cards whose details were read: checked.
  final Set<GridItem> seenCards;

  /// A grid card's details were just read (closed).
  final ValueChanged<GridItem>? onCardSeen;

  /// Above the title: what kind of page it is.
  final Widget? tag;

  const VeganuaryInfoView({
    super.key,
    required this.info,
    this.seenCards = const {},
    this.onCardSeen,
    this.tag,
  });

  @override
  Widget build(BuildContext context) {
    return _CenteredScroll(
      child: _SourcesScope(
        sources: info.sources,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._tagAbove(tag),
            if (info.image != null) ...[
              VeganuaryImage(info.image!, height: 420.h, fit: BoxFit.contain),
              SizedBox(height: AppSpacing.item),
            ],
            Text(
              info.title,
              textAlign: TextAlign.center,
              style: AppTextStyles.baloo36,
            ),
            for (final block in info.blocks) ...[
              SizedBox(height: AppSpacing.section),
              _VeganuaryBlockView(
                block: block,
                seenCards: seenCards,
                onCardSeen: onCardSeen,
              ),
            ],
            if (info.sources.isNotEmpty) ...[
              SizedBox(height: AppSpacing.section),
              _VeganuarySources(sources: info.sources),
            ],
          ],
        ),
      ),
    );
  }
}

/// Numbered like the `[1]` of the text, each opening its link.
class _VeganuarySources extends StatelessWidget {
  final List<VeganuarySource> sources;

  const _VeganuarySources({required this.sources});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 39.w, vertical: 24.h),
      decoration: ShapeDecoration(
        color: Colors.white.withValues(alpha: 0.6),
        shape: squircleBorder(
          radius: 48.r,
          side: const BorderSide(color: kBorderDefault, width: 1.5),
        ),
      ),
      // The taps' ink above the box's color
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(vertical: 12.h),
              child: Text('Sources',
                  style:
                      AppTextStyles.bodyBold13.copyWith(color: kTextPrimary)),
            ),
            for (int i = 0; i < sources.length; i++)
              Semantics(
                link: true,
                label: 'Source ${i + 1} : ${sources[i].label}',
                excludeSemantics: true,
                child: InkWell(
                  onTap: () =>
                      openExternalUrl(context, Uri.parse(sources[i].url)),
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 18.h),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 66.w,
                          child: Text('[${i + 1}]',
                              style: AppTextStyles.bodyBold13
                                  .copyWith(color: primary)),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(sources[i].label,
                                  style: AppTextStyles.bodyRegular13
                                      .copyWith(color: kTextPrimary)),
                              Text(
                                Uri.parse(sources[i].url).host,
                                style: AppTextStyles.bodyRegular12
                                    .copyWith(color: Colors.grey[600]),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 24.w),
                        Icon(Icons.open_in_new_rounded,
                            color: primary, size: 48.sp),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _VeganuaryBlockView extends StatelessWidget {
  final VeganuaryBlock block;
  final Set<GridItem> seenCards;
  final ValueChanged<GridItem>? onCardSeen;

  const _VeganuaryBlockView({
    required this.block,
    this.seenCards = const {},
    this.onCardSeen,
  });

  @override
  Widget build(BuildContext context) {
    return switch (block) {
      TextBlock(:final text) => VeganuaryRichText(text),
      BulletsBlock(:final items) => Column(
          children: [
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0) SizedBox(height: AppSpacing.section),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•', style: _bodyStyle),
                  SizedBox(width: 30.w),
                  Expanded(child: VeganuaryRichText(items[i])),
                ],
              ),
            ],
          ],
        ),
      ImageBlock(:final src, :final caption) => Column(
          children: [
            ClipSmoothRect(
              radius: squircleRadius(48.r),
              child: VeganuaryImage(src),
            ),
            if (caption != null) ...[
              SizedBox(height: 18.h),
              Text(
                caption,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyItalic12
                    .copyWith(color: Colors.grey[600]),
              ),
            ],
          ],
        ),
      CalloutBlock(:final text) => InfoBox(text: text),
      AppLinkBlock(:final label, target: AppLinkTarget.partners) =>
        _PartnersLink(label: label),
      AppLinkBlock(:final label, target: AppLinkTarget.b12Info) =>
        _B12InfoLink(label: label),
      AppLinkBlock(:final label, target: AppLinkTarget.b12Reminder) =>
        _B12ReminderLink(label: label),
      AppLinkBlock(:final label, target: AppLinkTarget.downloadAnswers) =>
        VeganuaryDownloadCard(
            download: VeganuaryDownload.answers, label: label),
      AppLinkBlock(:final label, target: AppLinkTarget.downloadRecipes) =>
        VeganuaryDownloadCard(
            download: VeganuaryDownload.recipes, label: label),
      AppLinkBlock(:final label, :final text, :final target) =>
        _AppLink(label: label, text: text, target: target),
      GridBlock(:final columns, :final items) => _VeganuaryGrid(
          columns: columns,
          items: items,
          seenCards: seenCards,
          onCardSeen: onCardSeen,
        ),
    };
  }
}

/// The partner shops as on the home page (cards with their promo code,
/// opening the shop's site), then the button to the full list. Only the
/// button while they load, or when they can't be (offline).
class _PartnersLink extends StatefulWidget {
  final String label;

  const _PartnersLink({required this.label});

  @override
  State<_PartnersLink> createState() => _PartnersLinkState();
}

class _PartnersLinkState extends State<_PartnersLink> {
  /// Kept for the session: the page is rebuilt on every swipe.
  static List<Partners>? _cached;

  List<Partners> _partners = _cached ?? const [];

  @override
  void initState() {
    super.initState();
    if (_cached == null) _load();
  }

  Future<void> _load() async {
    final partners = await ApiService.getPartners();
    if (partners.isNotEmpty) _cached = partners;
    if (!mounted) return;
    setState(() => _partners = partners);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: _partners.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.item),
                  child: SolidarityShopsSection(
                    partners: _partners,
                    showHeader: false,
                  ),
                ),
        ),
        _AppLink(label: widget.label, target: AppLinkTarget.partners),
      ],
    );
  }
}

class _B12InfoLink extends StatelessWidget {
  final String label;

  const _B12InfoLink({required this.label});

  @override
  Widget build(BuildContext context) {
    return SheetOptionTile(
      card: true,
      icon: Icons.menu_book_rounded,
      color: kAccentYellow,
      title: label,
      detail: 'Dosage, absorption, où en trouver : validé par une '
          'diététicienne',
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const B12InfoPage()),
      ),
    );
  }
}

/// Opens the reminder settings; once a reminder is set, says so and when.
class _B12ReminderLink extends StatefulWidget {
  final String label;

  const _B12ReminderLink({required this.label});

  @override
  State<_B12ReminderLink> createState() => _B12ReminderLinkState();
}

class _B12ReminderLinkState extends State<_B12ReminderLink> {
  B12ReminderSettings? _settings;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final settings = await B12ReminderService.getSettings();
    if (!mounted) return;
    setState(() => _settings = settings);
  }

  Future<void> _open() async {
    // Like from the settings and the dashboard's B12 banner
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const B12ReminderSettingsModal(),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    final enabled = settings?.enabled ?? false;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: enabled
          ? SheetOptionTile(
              card: true,
              key: const ValueKey('on'),
              icon: Icons.notifications_active_rounded,
              color: kSemanticSuccess,
              title: 'Rappel B12 activé',
              detail: settings!.getDescription(),
              onTap: _open,
            )
          : SheetOptionTile(
              card: true,
              key: const ValueKey('off'),
              icon: Icons.notifications_none_rounded,
              color: kAccentYellow,
              title: widget.label,
              detail: "Une notification aux jours et à l'heure de votre "
                  'choix',
              onTap: _open,
            ),
    );
  }
}

/// A button opening a page of the app, e.g. the map on the restaurants.
class _AppLink extends StatelessWidget {
  final String label;

  /// Instead of the target's own [_subtitle].
  final String? text;
  final AppLinkTarget target;

  const _AppLink({required this.label, this.text, required this.target});

  /// The same as where the feature is opened in the app (the menu's scan
  /// icon, the Scan page's Vegandex button); [_icon] otherwise.
  String? get _iconAsset => switch (target) {
        AppLinkTarget.scanner => 'lib/assets/images/icons/scan.webp',
        AppLinkTarget.vegandex => 'lib/assets/images/icons/pokeball.webp',
        _ => null,
      };

  IconData get _icon => switch (target) {
        AppLinkTarget.restaurantsMap => Icons.restaurant_rounded,
        AppLinkTarget.productsMap => Icons.storefront_rounded,
        AppLinkTarget.partners => Icons.local_offer_rounded,
        AppLinkTarget.searchCosmetics => FontAwesomeIcons.pumpSoap,
        AppLinkTarget.searchAdditives => FontAwesomeIcons.flask,
        // Shown with their _iconAsset
        AppLinkTarget.scanner => Icons.qr_code_scanner_rounded,
        AppLinkTarget.vegandex => Icons.catching_pokemon,
        // Shown as cards of their own (_B12InfoLink, _B12ReminderLink,
        // VeganuaryDownloadCard)
        AppLinkTarget.b12Info => Icons.menu_book_rounded,
        AppLinkTarget.b12Reminder => Icons.notifications_none_rounded,
        AppLinkTarget.downloadAnswers ||
        AppLinkTarget.downloadRecipes =>
          Icons.download_rounded,
      };

  /// Under the label, as a card; a plain button without one.
  String? get _subtitle => text ?? switch (target) {
        AppLinkTarget.restaurantsMap =>
          'Près de chez vous ou en voyage : 100 % véganes ou avec des '
              'options',
        AppLinkTarget.productsMap =>
          'Les produits véganes repérés en magasin par la communauté',
        AppLinkTarget.scanner =>
          "Un aliment ou un cosmétique : l'app vous dit s'il est végane",
        AppLinkTarget.searchCosmetics =>
          'Une marque est-elle végane, cruelty free ?',
        AppLinkTarget.searchAdditives => "D'origine animale ou végétale ?",
        AppLinkTarget.vegandex => 'Des produits véganes à collectionner',
        _ => null,
      };

  Future<void> _search(
      BuildContext context, ProductSearchCategory category) async {
    final openScan = VeganuaryLinkScope.openScanOf(context);
    // Like on the Scan page: a barcode picked comes back to be looked up
    final barcode = await Navigator.of(context).push<String>(
      MaterialPageRoute(
          builder: (_) => ProductSearchPage(initialCategory: category)),
    );
    if (barcode != null && barcode.isNotEmpty) openScan?.call(barcode);
  }

  void _open(BuildContext context) {
    switch (target) {
      case AppLinkTarget.b12Info:
      case AppLinkTarget.b12Reminder:
      case AppLinkTarget.downloadAnswers:
      case AppLinkTarget.downloadRecipes:
        break; // Shown as cards of their own
      case AppLinkTarget.restaurantsMap:
        VeganuaryLinkScope.openMapOf(context)?.call('restaurants');
      case AppLinkTarget.productsMap:
        VeganuaryLinkScope.openMapOf(context)?.call('shops');
      case AppLinkTarget.partners:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PartnersPage()),
        );
      case AppLinkTarget.scanner:
        VeganuaryLinkScope.openScanOf(context)?.call(null);
      case AppLinkTarget.searchCosmetics:
        _search(context, ProductSearchCategory.cosmetique);
      case AppLinkTarget.searchAdditives:
        _search(context, ProductSearchCategory.additif);
      case AppLinkTarget.vegandex:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const VegandexPage()),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Nowhere to go (e.g. in a grid card's bottom sheet): no button
    if ((target == AppLinkTarget.restaurantsMap ||
            target == AppLinkTarget.productsMap) &&
        VeganuaryLinkScope.openMapOf(context) == null) {
      return const SizedBox.shrink();
    }
    if (target == AppLinkTarget.scanner &&
        VeganuaryLinkScope.openScanOf(context) == null) {
      return const SizedBox.shrink();
    }
    final subtitle = _subtitle;
    if (subtitle != null) {
      final iconAsset = _iconAsset;
      return SheetOptionTile(
        card: true,
        icon: iconAsset == null ? _icon : null,
        iconAsset: iconAsset,
        color: kAccentYellow,
        title: label,
        detail: subtitle,
        onTap: () => _open(context),
      );
    }
    final primary = Theme.of(context).colorScheme.primary;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => _open(context),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 45.w, vertical: 39.h),
          decoration: ShapeDecoration(
            color: Colors.white,
            shape: squircleBorder(
              radius: 48.r,
              side: const BorderSide(color: kBorderDefault, width: 1.5),
            ),
          ),
          child: Row(
            children: [
              Icon(_icon, color: primary, size: 60.sp),
              SizedBox(width: 36.w),
              Expanded(
                child: Text(
                  label,
                  style: AppTextStyles.bodyBold15.copyWith(color: kTextPrimary),
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: Colors.grey[500], size: 66.sp),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rows of [columns] cards of the same height. Cards with details open them
/// in a bottom sheet, then show a check; the first one pulses until one is read.
class _VeganuaryGrid extends StatelessWidget {
  final int columns;
  final List<GridItem> items;
  final Set<GridItem> seenCards;
  final ValueChanged<GridItem>? onCardSeen;

  const _VeganuaryGrid({
    required this.columns,
    required this.items,
    required this.seenCards,
    required this.onCardSeen,
  });

  Future<void> _open(BuildContext context, GridItem item) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _InfoSheet(
        info: item.details!,
        emoji: item.emoji,
        button: item.detailsButton,
      ),
    );
    // Read, however it was closed (button, swipe down, tap outside)
    onCardSeen?.call(item);
  }

  @override
  Widget build(BuildContext context) {
    final spacing = 30.w;
    final noneSeen = !items.any(seenCards.contains);
    Widget cardAt(int i) {
      final item = items[i];
      final card = _GridCard(
        item: item,
        horizontal: columns == 1,
        seen: seenCards.contains(item),
        onTap: item.details == null ? null : () => _open(context, item),
      );
      if (item.details == null) return card;
      // Shows the cards can be opened, as long as none was
      return AttentionPulse(
        enabled: noneSeen &&
            item == items.firstWhere((other) => other.details != null),
        radius: 48.r,
        color: Theme.of(context).colorScheme.primary,
        child: card,
      );
    }

    return Column(
      children: [
        for (int start = 0; start < items.length; start += columns) ...[
          if (start > 0) SizedBox(height: spacing),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = start; i < start + columns; i++) ...[
                  if (i > start) SizedBox(width: spacing),
                  Expanded(
                    // The last row keeps the cards' width
                    child:
                        i < items.length ? cardAt(i) : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _GridCard extends StatelessWidget {
  final GridItem item;

  /// Image beside the text (a single column), for longer texts.
  final bool horizontal;

  /// Its details were read.
  final bool seen;

  /// Opens its details; null without any.
  final VoidCallback? onTap;

  const _GridCard({
    required this.item,
    required this.horizontal,
    required this.seen,
    required this.onTap,
  });

  static IconData _linkIcon(String url) {
    final host = Uri.parse(url).host;
    if (host.contains('instagram.com')) return FontAwesomeIcons.instagram;
    if (host.contains('youtube.com')) return FontAwesomeIcons.youtube;
    return Icons.language_rounded;
  }

  static IconData _tileIcon(String name) => switch (name) {
        'book' => FontAwesomeIcons.book,
        'podcast' => FontAwesomeIcons.podcast,
        'instagram' => FontAwesomeIcons.instagram,
        _ => Icons.language_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final image = item.image != null && item.cover
        ? AspectRatio(
            aspectRatio: 2 / 3,
            child: ClipSmoothRect(
              radius: squircleRadius(12.r),
              child: VeganuaryImage(item.image!),
            ),
          )
        : item.image != null
            ? AspectRatio(
                aspectRatio: 1,
                // A logo or a portrait, to follow: rounded like an app icon
                child: item.links.isEmpty
                    ? VeganuaryImage(item.image!, fit: BoxFit.contain)
                    : ClipSmoothRect(
                        radius: squircleRadius(36.r),
                        child: VeganuaryImage(item.image!, fit: BoxFit.contain),
                      ),
              )
            : item.emoji != null
                ? Center(
                    child: Text(item.emoji!, style: TextStyle(fontSize: 96.sp)),
                  )
                : item.icon != null
                    ? AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(
                            color: kSecondaryTag,
                            shape: squircleBorder(radius: 36.r),
                          ),
                          child: FaIcon(_tileIcon(item.icon!),
                              color: kAccentYellow, size: 80.sp),
                        ),
                      )
                    : null;
    final textAlign = horizontal ? TextAlign.start : TextAlign.center;
    final texts = [
      Text(
        item.label,
        textAlign: textAlign,
        style: AppTextStyles.bodyBold13.copyWith(color: kTextPrimary),
      ),
      if (item.text != null) ...[
        SizedBox(height: 6.h),
        VeganuaryRichText(
          item.text!,
          textAlign: textAlign,
          style: AppTextStyles.bodyRegular12
              .copyWith(color: Colors.grey[600], height: 1.3),
        ),
      ],
      if (item.links.isNotEmpty) ...[
        SizedBox(height: 18.h),
        Wrap(
          alignment: horizontal ? WrapAlignment.start : WrapAlignment.center,
          spacing: 18.w,
          runSpacing: 12.h,
          children: [
            for (final link in item.links)
              TagChip(
                label: link.label,
                icon: _linkIcon(link.url),
                color: Theme.of(context).colorScheme.primary,
                onTap: () => openExternalUrl(context, Uri.parse(link.url)),
              ),
          ],
        ),
      ],
    ];

    final card = Container(
      padding: EdgeInsets.all(30.w),
      decoration: ShapeDecoration(
        color: Colors.white,
        shape: squircleBorder(
          radius: 48.r,
          side: BorderSide(
            color: seen ? kAccentYellow : kBorderDefault,
            width: seen ? 2 : 1.5,
          ),
        ),
      ),
      child: horizontal
          ? Row(
              children: [
                if (image != null) ...[
                  // An emoji takes less room than a picture
                  SizedBox(
                      width: item.emoji != null ? 150.w : 210.w, child: image),
                  SizedBox(width: 36.w),
                ],
                Expanded(
                  child: Column(
                    // Beside the image, when shorter than it
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: texts,
                  ),
                ),
              ],
            )
          : Column(
              children: [
                if (image != null) ...[image, SizedBox(height: 18.h)],
                ...texts,
              ],
            ),
    );
    if (onTap == null) {
      if (item.links.isEmpty) return card;
      // The whole card follows its first link (its chips, each their own)
      return Semantics(
        link: true,
        label: item.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () =>
              openExternalUrl(context, Uri.parse(item.links.first.url)),
          child: card,
        ),
      );
    }

    return Semantics(
      button: true,
      label: seen ? '${item.label}, lu' : item.label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            card,
            // Like a day done on the path
            Positioned(
              top: 18.w,
              right: 18.w,
              child: AnimatedScale(
                scale: seen ? 1 : 0,
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutBack,
                child: Container(
                  width: 54.w,
                  height: 54.w,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: kAccentYellow,
                  ),
                  child: Icon(Icons.check_rounded,
                      color: Colors.white, size: 38.sp),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Information in a bottom sheet (a grid card's details, an idée reçue
/// read again): scrolls when longer than most of the screen
/// (testimonials, cards with photos).
class _InfoSheet extends StatelessWidget {
  final VeganuaryInfo info;

  /// Big, above the title: not only text (testimonials).
  final String? emoji;

  /// The label of the button closing it, "J'ai compris" by default.
  final String? button;

  const _InfoSheet({required this.info, this.emoji, this.button});

  @override
  Widget build(BuildContext context) {
    final details = info;
    final emoji = this.emoji;
    final media = MediaQuery.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: media.size.height * 0.85),
      child: BottomSheetShell(
        padding: EdgeInsets.only(
          left: 48.w,
          right: 48.w,
          top: 12.h,
          bottom: media.padding.bottom + 48.w,
        ),
        child: Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: _SourcesScope(
                    sources: details.sources,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // The card's emoji, big: not only text (testimonials)
                        if (emoji != null) ...[
                          Center(
                            child: Container(
                              width: 200.w,
                              height: 200.w,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Text(emoji,
                                  style: TextStyle(fontSize: 96.sp)),
                            ),
                          ),
                          SizedBox(height: AppSpacing.item),
                        ],
                        Text(details.title,
                            style: AppTextStyles.baloo22,
                            textAlign: TextAlign.center),
                        for (final block in details.blocks) ...[
                          SizedBox(height: AppSpacing.item),
                          _VeganuaryBlockView(block: block),
                        ],
                        if (details.sources.isNotEmpty) ...[
                          SizedBox(height: AppSpacing.item),
                          _VeganuarySources(sources: details.sources),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(height: 48.w),
              SizedBox(
                width: double.infinity,
                child: AppButton(
                  label: button ?? "J'ai compris",
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The idées reçues to pick from, then the ones picked the days before:
/// checked and greyed out, with their summary, to be read again.
class VeganuaryMythPicker extends StatelessWidget {
  final String title;
  final List<VeganuaryMyth> myths;
  final String? selectedId;
  final ValueChanged<String> onSelected;

  /// Picked the days before, in order.
  final List<VeganuaryMyth> seen;

  /// Above the title: what kind of page it is.
  final Widget? tag;

  const VeganuaryMythPicker({
    super.key,
    required this.title,
    required this.myths,
    required this.selectedId,
    required this.onSelected,
    this.seen = const [],
    this.tag,
  });

  Future<void> _readAgain(BuildContext context, VeganuaryMyth myth) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _InfoSheet(info: myth.answer, button: 'Fermer'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.pageHorizontal, vertical: 48.h),
      children: [
        ..._tagAbove(tag),
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppTextStyles.baloo26
              .copyWith(fontWeight: FontWeight.w700, height: 1.15),
        ),
        SizedBox(height: AppSpacing.section),
        for (final myth in myths) ...[
          _ChoiceOption(
            label: myth.label,
            highlight: myth.id == selectedId ? _ChoiceHighlight.picked : null,
            onTap: () => onSelected(myth.id),
          ),
          SizedBox(height: AppSpacing.item),
        ],
        // The pool is as big as the week: one a day, all done by its end
        SizedBox(height: AppSpacing.item),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: Colors.grey[600], size: 48.sp),
            SizedBox(width: 18.w),
            Expanded(
              child: Text(
                'Ne vous inquiétez pas, à la fin de la semaine vous les aurez '
                'toutes vues !',
                style: AppTextStyles.bodyRegular13
                    .copyWith(color: Colors.grey[600]),
              ),
            ),
          ],
        ),
        if (seen.isNotEmpty) ...[
          SizedBox(height: AppSpacing.section),
          Semantics(
            container: true,
            header: true,
            child: Text('Vues précédemment', style: AppTextStyles.baloo22),
          ),
          SizedBox(height: AppSpacing.afterTitle),
          for (final myth in seen) ...[
            _SeenMythCard(myth: myth, onTap: () => _readAgain(context, myth)),
            SizedBox(height: AppSpacing.item),
          ],
        ],
      ],
    );
  }
}

/// An idée reçue picked a day before: checked and greyed out, its summary
/// (its recap's points) under it, its answer read again when tapped.
class _SeenMythCard extends StatelessWidget {
  final VeganuaryMyth myth;
  final VoidCallback onTap;

  const _SeenMythCard({required this.myth, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final grey = Colors.grey[600]!;
    final bullets = myth.recap?.bullets ?? const <String>[];
    return Semantics(
      button: true,
      label: '${myth.label}, déjà vue. Relire la réponse',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 51.w, vertical: 45.h),
          decoration: ShapeDecoration(
            color: kLockedFill.withValues(alpha: 0.35),
            shape: squircleBorder(
              radius: 48.r,
              side: const BorderSide(color: kBorderDefault, width: 1.5),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 66.w,
                height: 66.w,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: kLockedContent,
                ),
                child: Icon(Icons.check_rounded,
                    color: Colors.white, size: 46.sp),
              ),
              SizedBox(width: 39.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      myth.label,
                      style: AppTextStyles.bodyBold15.copyWith(color: grey),
                    ),
                    for (final bullet in bullets) ...[
                      SizedBox(height: 12.h),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('•  ',
                              style: AppTextStyles.bodyRegular13
                                  .copyWith(color: grey)),
                          Expanded(
                            child: VeganuaryRichText(
                              bullet,
                              style: AppTextStyles.bodyRegular13
                                  .copyWith(color: grey),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: 18.w),
              Icon(Icons.chevron_right_rounded, color: grey, size: 60.sp),
            ],
          ),
        ),
      ),
    );
  }
}

/// A quiz question: once a choice is tapped, it shows in green, orange
/// (half right) or red, the right ones in green, then the explanation.
class VeganuaryQuizView extends StatelessWidget {
  final QuizStep quiz;

  /// Index of the choice picked, null until answered.
  final int? selected;

  /// Rereading a done day: [selected] is the right answer, shown without
  /// a verdict.
  final bool reviewing;
  final ValueChanged<int> onSelected;

  /// Above the question: what kind of page it is.
  final Widget? tag;

  const VeganuaryQuizView({
    super.key,
    required this.quiz,
    required this.selected,
    this.reviewing = false,
    required this.onSelected,
    this.tag,
  });

  _ChoiceHighlight? _highlightOf(int index) {
    if (selected == null) return null;
    final result = quiz.choices[index].result;
    if (index != selected && result != QuizResult.right) return null;
    return switch (result) {
      QuizResult.right => _ChoiceHighlight.right,
      QuizResult.partial => _ChoiceHighlight.partial,
      QuizResult.wrong => _ChoiceHighlight.wrong,
    };
  }

  @override
  Widget build(BuildContext context) {
    final picked =
        selected == null || reviewing ? null : _highlightOf(selected!);
    return ListView(
      padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.pageHorizontal, vertical: 48.h),
      children: [
        ..._tagAbove(tag),
        Text(
          quiz.question,
          textAlign: TextAlign.center,
          style: AppTextStyles.baloo26
              .copyWith(fontWeight: FontWeight.w700, height: 1.15),
        ),
        SizedBox(height: AppSpacing.section),
        for (int i = 0; i < quiz.choices.length; i++) ...[
          _ChoiceOption(
            label: quiz.choices[i].text,
            highlight: _highlightOf(i),
            // Answered once
            onTap: selected == null ? () => onSelected(i) : null,
          ),
          SizedBox(height: AppSpacing.item),
        ],
        AnimatedReveal(
          visible: selected != null,
          child: Padding(
            padding: EdgeInsets.only(top: AppSpacing.item),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (picked?.verdict != null) ...[
                  Text(
                    picked!.verdict!,
                    style:
                        AppTextStyles.bodyBold15.copyWith(color: picked.color),
                  ),
                  SizedBox(height: 18.h),
                ],
                VeganuaryRichText(quiz.explanation),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

enum _ChoiceHighlight {
  /// An idée reçue picked
  picked(kAccentYellow, Icons.check_rounded, null),
  right(kSemanticSuccess, Icons.check_rounded, 'Bonne réponse !'),
  partial(kSemanticWarning, Icons.remove_rounded, 'Presque !'),
  wrong(kSemanticError, Icons.close_rounded, 'Pas tout à fait…');

  final Color color;
  final IconData icon;

  /// Above a quiz's explanation, for the answer picked.
  final String? verdict;

  const _ChoiceHighlight(this.color, this.icon, this.verdict);

  Color get background =>
      this == picked ? kSecondaryTag : color.withValues(alpha: 0.1);
}

/// An idée reçue to pick, or a quiz answer.
class _ChoiceOption extends StatelessWidget {
  final String label;

  /// Null: not picked (nor the right answer).
  final _ChoiceHighlight? highlight;

  /// Null once it can't be picked anymore.
  final VoidCallback? onTap;

  const _ChoiceOption({
    required this.label,
    required this.highlight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final highlight = this.highlight;
    final selected = highlight != null;
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: EdgeInsets.symmetric(horizontal: 51.w, vertical: 54.h),
          decoration: ShapeDecoration(
            color: highlight?.background ?? Colors.white.withValues(alpha: 0.6),
            shape: squircleBorder(
              radius: 48.r,
              side: BorderSide(
                color: highlight?.color ?? kBorderDefault,
                width: selected ? 2 : 1.5,
              ),
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 66.w,
                height: 66.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: highlight?.color ?? Colors.transparent,
                  border: selected
                      ? null
                      : Border.all(color: kBorderDefault, width: 2),
                ),
                child: selected
                    ? Icon(highlight.icon, color: Colors.white, size: 46.sp)
                    : null,
              ),
              SizedBox(width: 39.w),
              Expanded(
                child: Text(
                  label,
                  style: AppTextStyles.bodyRegular15
                      .copyWith(color: highlight?.color ?? kTextPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The week's recipe. The user won't necessarily cook it right now, so
/// it's offered to download as an image (through the share sheet, which
/// can save it to the photos), like the vegan anniversary card.
class VeganuaryRecipeView extends StatefulWidget {
  final RecipeStep recipe;

  /// At the top (not in the downloaded image): what kind of page it is.
  final Widget? tag;

  const VeganuaryRecipeView({super.key, required this.recipe, this.tag});

  @override
  State<VeganuaryRecipeView> createState() => _VeganuaryRecipeViewState();
}

class _VeganuaryRecipeViewState extends State<VeganuaryRecipeView> {
  // Wraps the recipe (not the download invitation) so it can be captured
  // to an image identical to what's shown. In a SingleChildScrollView, not
  // a ListView, so the parts scrolled out are laid out and captured too.
  final GlobalKey _recipeKey = GlobalKey();
  bool _downloading = false;

  RecipeStep get recipe => widget.recipe;

  Future<void> _download(BuildContext buttonContext) async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      final file = await captureImageFile(_recipeKey, recipe.fileName);
      if (file == null || !buttonContext.mounted) return;

      // The image alone: the credit is written on it
      await shareImageFiles(buttonContext, [file]);
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.only(top: 24.h, bottom: 48.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding:
                EdgeInsets.symmetric(horizontal: AppSpacing.pageHorizontal),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._tagAbove(widget.tag),
                _buildDownloadInvitation(),
              ],
            ),
          ),
          RepaintBoundary(
            key: _recipeKey,
            child: VeganuaryRecipeSheet(recipe: recipe),
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadInvitation() {
    return Container(
      padding: EdgeInsets.all(45.w),
      decoration: ShapeDecoration(
        color: kSecondaryTag,
        shape: squircleBorder(
          radius: 48.r,
          side: const BorderSide(color: kAccentYellow),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              "Pas le temps de cuisiner aujourd'hui ? Gardez la recette "
              'pour plus tard.',
              style: AppTextStyles.bodyMedium13.copyWith(color: kTextPrimary),
            ),
          ),
          SizedBox(width: 30.w),
          // Own context: the share popover (iPad) points at the button
          Builder(
            builder: (buttonContext) => AppButton(
              label: 'Télécharger',
              icon: Icons.download_rounded,
              compact: true,
              isLoading: _downloading,
              backgroundColor: kAccentYellow,
              disabledBackgroundColor: kAccentYellow,
              onPressed: () => _download(buttonContext),
            ),
          ),
        ],
      ),
    );
  }
}

/// A recipe as downloaded: photo, title, credit, ingredients and steps, on
/// an opaque background for the image not to come out transparent.
class VeganuaryRecipeSheet extends StatelessWidget {
  final RecipeStep recipe;

  const VeganuaryRecipeSheet({super.key, required this.recipe});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: kBackgroundGradientBottom,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.section),
        child: _buildRecipe(context),
      ),
    );
  }

  Widget _buildRecipe(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.pageHorizontal),
          child: Text(
            'La recette végane du jour !',
            textAlign: TextAlign.center,
            style: AppTextStyles.baloo22.copyWith(color: Colors.grey[600]),
          ),
        ),
        SizedBox(height: AppSpacing.afterTitle),
        if (recipe.image != null)
          Padding(
            padding:
                EdgeInsets.symmetric(horizontal: AppSpacing.pageHorizontal),
            // Whole, at its own proportions: a portrait photo isn't cropped
            child: ClipSmoothRect(
              radius: squircleRadius(48.r),
              child: VeganuaryImage(recipe.image!),
            ),
          ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.pageHorizontal),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (recipe.image != null) SizedBox(height: AppSpacing.section),
              Text(
                recipe.title,
                textAlign: TextAlign.center,
                style: AppTextStyles.baloo36,
              ),
              if (recipe.credit != null) ...[
                SizedBox(height: AppSpacing.item),
                _RecipeCreditCard(recipe.credit!),
              ],
              SizedBox(height: AppSpacing.section),
              Text(
                recipe.servings == null
                    ? 'Ingrédients'
                    : 'Ingrédients pour ${recipe.servings}',
                style: AppTextStyles.baloo22,
              ),
              SizedBox(height: AppSpacing.afterTitle),
              for (final group in recipe.ingredients) ...[
                if (group.title != null)
                  Padding(
                    padding: EdgeInsets.only(top: 18.h, bottom: 18.h),
                    child: Text(
                      group.title!,
                      style: AppTextStyles.bodyBold15
                          .copyWith(color: kTextPrimary),
                    ),
                  ),
                for (final ingredient in group.items)
                  Padding(
                    padding: EdgeInsets.only(bottom: 18.h),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('•', style: _bodyStyle),
                        SizedBox(width: 30.w),
                        Expanded(child: VeganuaryRichText(ingredient)),
                      ],
                    ),
                  ),
              ],
              SizedBox(height: AppSpacing.section),
              Semantics(
                container: true,
                header: true,
                child: Text('Étapes', style: AppTextStyles.baloo22),
              ),
              SizedBox(height: AppSpacing.afterTitle),
              for (int i = 0; i < recipe.steps.length; i++)
                Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.item),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 60.w,
                        child: Text(
                          '${i + 1}.',
                          style: _bodyStyle.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.primary),
                        ),
                      ),
                      Expanded(child: VeganuaryRichText(recipe.steps[i])),
                    ],
                  ),
                ),
              // Where the downloaded image comes from
              SizedBox(height: AppSpacing.afterTitle),
              Text(
                '31 premiers jours véganes · 321 Vegan',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyRegular12
                    .copyWith(color: Colors.grey[500]),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Who the recipe comes from: their portrait, name and links. The links
/// are written out (site, @account) so they stay readable in the
/// downloaded image.
class _RecipeCreditCard extends StatelessWidget {
  final RecipeCredit credit;

  const _RecipeCreditCard(this.credit);

  @override
  Widget build(BuildContext context) {
    final linkColor = Theme.of(context).colorScheme.primary;
    return AppCard(
      padding: EdgeInsets.all(36.w),
      child: Row(
        children: [
          if (credit.image != null) ...[
            ClipOval(
              child: SizedBox.square(
                dimension: 220.w,
                child: VeganuaryImage(credit.image!, height: 220.w),
              ),
            ),
            SizedBox(width: 36.w),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Une recette de',
                  style: AppTextStyles.bodyRegular12
                      .copyWith(color: Colors.grey[600]),
                ),
                Text(
                  credit.name,
                  style: AppTextStyles.bodyBold15.copyWith(color: kTextPrimary),
                ),
                SizedBox(height: 18.h),
                Wrap(
                  spacing: 18.w,
                  runSpacing: 12.h,
                  children: [
                    if (credit.blog != null)
                      TagChip(
                        label: credit.blogLabel!,
                        icon: Icons.language_rounded,
                        color: linkColor,
                        onTap: () =>
                            openExternalUrl(context, Uri.parse(credit.blog!)),
                      ),
                    if (credit.instagram != null)
                      TagChip(
                        label: credit.instagramLabel!,
                        icon: FontAwesomeIcons.instagram,
                        color: linkColor,
                        onTap: () => openExternalUrl(
                            context, Uri.parse(credit.instagram!)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown once a day is done for the first time: its number, big, and the
/// days of the week ticked so far. Once the whole week is done, the
/// course's badge evolving instead of the usual illustration: the rat
/// getting its item of the week (see [VeganuaryRat]); its medal the last
/// day, and the rat as an avatar. The first week, the box the rat comes
/// out of at its end, a little more stirring each day; the next ones, the
/// parcel next to it its item comes out of, a post stamp more on it each
/// day.
class VeganuaryDoneView extends StatelessWidget {
  final int day;

  /// Numbers of the days of the week, in order.
  final List<int> weekDays;
  final Set<int> completedDays;

  /// The next day is already open (days missed to catch up).
  final bool nextAvailable;

  /// The week's item for the rat, and the story shared ("Semaine N
  /// terminée !").
  final int weekNumber;

  /// Once the illustration shows what's new: the rat's item of the week,
  /// the first week's box landing or stirring (for a vibration).
  final VoidCallback? onRevealed;

  /// The week done: once the rat's animation is over, for the badge's
  /// sheet.
  final VoidCallback? onBadgeShown;

  const VeganuaryDoneView({
    super.key,
    required this.day,
    required this.weekDays,
    required this.completedDays,
    required this.nextAvailable,
    required this.weekNumber,
    this.onRevealed,
    this.onBadgeShown,
  });

  bool get _weekCompleted => weekDays.every(completedDays.contains);

  @override
  Widget build(BuildContext context) {
    final isLastDay = day >= VeganuaryService.totalDays;
    final message = isLastDay
        ? 'Bravo, vous avez parcouru les ${VeganuaryService.totalDays} '
            'jours du parcours ! Votre rat a gagné sa médaille, et vous un '
            'nouvel avatar.'
        : _weekCompleted
            ? 'Vous avez été là jour après jour, et ça paie : vous en savez '
                'maintenant beaucoup plus.\nContinuez comme ça !'
            : nextAvailable
                ? 'Étape terminée, bien joué ! 🎉\nVous rattrapez votre '
                    'retard : le jour ${day + 1} vous attend déjà.'
                : 'Étape terminée, bien joué ! 🎉\nVous êtes allé·e '
                    "jusqu'au bout aujourd'hui. Rendez-vous demain pour la "
                    'suite.';
    final yellowTitle =
        AppTextStyles.baloo30Bold.copyWith(color: kAccentYellow);
    final dayIndex = weekDays.indexOf(day);
    // The first week, before the rat is out: its box, day after day. The
    // next ones, a parcel next to it: a stamp more on it each day
    final boxStage = weekNumber == 1 ? dayIndex : -1;
    final parcelStage = VeganuaryRat.inParcel(weekNumber) ? dayIndex : -1;
    final image = _weekCompleted
        ? VeganuaryRat.image(weekNumber)
        : boxStage >= 0
            ? VeganuaryRat.box(boxStage)
            : parcelStage >= 0
                // The stamps too small in a story: the rat as it is
                ? VeganuaryRat.image(weekNumber - 1)
                : 'lib/assets/images/characters/avocado.webp';
    return _CenteredScroll(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_weekCompleted)
            VeganuaryRatUnlock(
              week: weekNumber,
              height: 480.h,
              stamps: weekDays.length - 1,
              onDressed: onRevealed,
              onFinished: onBadgeShown,
            )
          else if (boxStage >= 0)
            VeganuaryRatBox(
              stage: boxStage,
              height: 480.h,
              onRevealed: onRevealed,
            )
          else if (parcelStage >= 0)
            VeganuaryRatParcel(
              week: weekNumber,
              stage: parcelStage,
              height: 480.h,
              onRevealed: onRevealed,
            )
          else
            VeganuaryImage(image, height: 480.h, fit: BoxFit.contain),
          SizedBox(height: AppSpacing.section),
          Text(
            '$day',
            style: AppTextStyles.baloo90.copyWith(color: kAccentYellow),
          ),
          Text(day > 1 ? 'jours !' : 'jour !', style: yellowTitle),
          if (isLastDay) ...[
            SizedBox(height: AppSpacing.section),
            Text("Ligne d'arrivée franchie !",
                textAlign: TextAlign.center, style: yellowTitle),
          ] else if (_weekCompleted) ...[
            SizedBox(height: AppSpacing.section),
            Text(weekNumber > 1 ? 'Votre badge évolue !' : 'Badge débloqué !',
                textAlign: TextAlign.center, style: yellowTitle),
          ],
          SizedBox(height: AppSpacing.section),
          Text(message, textAlign: TextAlign.center, style: _bodyStyle),
          if (isLastDay) ...[
            SizedBox(height: AppSpacing.item),
            const _RatAvatarButton(),
          ],
          SizedBox(height: AppSpacing.section * 1.5),
          // Shrinks rather than overflowing on a narrow screen
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                for (final weekDay in weekDays)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 18.w),
                    child: _WeekDayDot(
                      day: weekDay,
                      done: completedDays.contains(weekDay),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: AppSpacing.section * 1.5),
          // The last day: a certificate instead of the progress
          if (isLastDay)
            const VeganuaryCertificateButton()
          else
            VeganuaryShareProgressButton(
              day: day,
              totalDays: VeganuaryService.totalDays,
              completedDays: completedDays,
              image: image,
              weekDone: _weekCompleted ? weekNumber : null,
            ),
        ],
      ),
    );
  }
}

/// The last day: the rat (without its outfit) as the avatar in one tap.
class _RatAvatarButton extends StatefulWidget {
  const _RatAvatarButton();

  @override
  State<_RatAvatarButton> createState() => _RatAvatarButtonState();
}

class _RatAvatarButtonState extends State<_RatAvatarButton> {
  bool _saving = false;
  bool _done = false;

  Future<void> _use() async {
    setState(() => _saving = true);
    await useVeganuaryRatAsAvatar();
    if (mounted) {
      setState(() {
        _saving = false;
        _done = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppButton(
      label: _done ? "C'est votre avatar !" : 'En faire mon avatar',
      icon: _done ? Icons.check_rounded : Icons.face_rounded,
      compact: true,
      isLoading: _saving,
      backgroundColor: kAccentYellow,
      disabledBackgroundColor: kAccentYellow,
      onPressed: _done ? null : _use,
    );
  }
}

class _WeekDayDot extends StatelessWidget {
  final int day;
  final bool done;

  const _WeekDayDot({required this.day, required this.done});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Jour $day${done ? ', terminé' : ''}',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            '$day',
            style: AppTextStyles.bodyBold13
                .copyWith(color: done ? kAccentYellow : Colors.grey[500]),
          ),
          SizedBox(height: 18.h),
          Container(
            width: 84.w,
            height: 84.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? kAccentYellow : kLockedFill,
            ),
            child: done
                ? Icon(Icons.check_rounded, color: Colors.white, size: 50.sp)
                : null,
          ),
        ],
      ),
    );
  }
}

/// After the last day's done page, the first time: the course is free,
/// like all of 321 Vegan, thanks to those who support the app; a link to
/// do so (the Premium page), or thanks to those who already do. Found
/// again under the finish line (see [VeganuarySupportLink]).
class VeganuarySupportView extends StatelessWidget {
  const VeganuarySupportView({super.key});

  /// On its own page, a back button on top.
  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            foregroundColor: Colors.black87,
          ),
          body: const SafeArea(top: false, child: VeganuarySupportView()),
        ),
      ),
    ));
  }

  /// The Premium page's tiers, small to big.
  static const _tiers = ['seed', 'flower', 'tree'];

  @override
  Widget build(BuildContext context) {
    // Back from the Premium page with a subscription: thanks
    return ValueListenableBuilder<int>(
      valueListenable: SubscriptionService.revision,
      builder: (context, _, __) {
        final supporter = SubscriptionService.isSubscribed;
        const days = VeganuaryService.totalDays;
        return _CenteredScroll(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (i, tier) in _tiers.indexed)
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12.w),
                      child: Image.asset(
                        'lib/assets/images/buy-premium/$tier.webp',
                        height: (220 + 100 * i).h,
                      ),
                    ),
                ],
              ),
              SizedBox(height: AppSpacing.section),
              Text(
                supporter
                    ? 'Merci pour votre soutien !'
                    : 'Le parcours vous a plu ?',
                textAlign: TextAlign.center,
                style: AppTextStyles.baloo36.copyWith(height: 38 / 36),
              ),
              SizedBox(height: AppSpacing.afterTitle),
              Text(
                supporter
                    ? 'Comme tout 321 Vegan, les $days jours du parcours sont '
                        "gratuits, sans publicité et open source : c'est "
                        "grâce à des soutiens comme le vôtre. Merci d'en "
                        'faire partie !'
                    : 'Comme tout 321 Vegan, les $days jours du parcours sont '
                        'gratuits, sans publicité et open source. '
                        "L'app vit grâce à celles et ceux qui la soutiennent : "
                        "en passant Premium, vous l'aidez à rester gratuite "
                        'pour tout le monde.',
                textAlign: TextAlign.center,
                style: _bodyStyle,
              ),
              if (!supporter) ...[
                SizedBox(height: AppSpacing.section),
                SheetOptionTile(
                  card: true,
                  icon: Icons.favorite_rounded,
                  color: kAccentYellow,
                  title: 'Soutenir 321 Vegan',
                  detail: 'Trois paliers au choix, selon vos moyens',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const SubscriptionPage(
                      title: "Merci d'avoir suivi\nle parcours !",
                      source: 'Fin du parcours',
                    ),
                  )),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Under the finish line once the course is done: the page to support the
/// app ([VeganuarySupportView]), only seen once at its end otherwise.
class VeganuarySupportLink extends StatelessWidget {
  const VeganuarySupportLink({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: SubscriptionService.revision,
      builder: (context, _, __) {
        final supporter = SubscriptionService.isSubscribed;
        return SheetOptionTile(
          card: true,
          icon: Icons.favorite_rounded,
          color: kAccentYellow,
          title: supporter ? 'Merci pour votre soutien' : 'Soutenir 321 Vegan',
          detail: supporter
              ? 'Grâce à vous, le parcours reste gratuit'
              : "Le parcours vous a plu ? Aidez l'app à rester gratuite",
          onTap: () => VeganuarySupportView.open(context),
        );
      },
    );
  }
}

/// "Ce que vous avez appris aujourd'hui", the last page of a day.
class VeganuaryRecapView extends StatelessWidget {
  final List<VeganuaryRecapCard> cards;

  /// Above the title: what kind of page it is.
  final Widget? tag;

  const VeganuaryRecapView({super.key, required this.cards, this.tag});

  @override
  Widget build(BuildContext context) {
    return _CenteredScroll(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._tagAbove(tag),
          Text(
            'Récapitulatif du jour',
            textAlign: TextAlign.center,
            // Figma: line-height 38
            style: AppTextStyles.baloo36.copyWith(height: 38 / 36),
          ),
          for (final card in cards) ...[
            SizedBox(height: AppSpacing.section),
            VeganuaryRecapCardView(card: card),
          ],
        ],
      ),
    );
  }
}

/// A card of "Ce que vous avez appris" (end of a day, fiches récap' of a
/// week).
class VeganuaryRecapCardView extends StatelessWidget {
  final VeganuaryRecapCard card;

  const VeganuaryRecapCardView({super.key, required this.card});

  @override
  Widget build(BuildContext context) {
    final iconSize = 120.w;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 51.w, vertical: 60.h),
      decoration: ShapeDecoration(
        color: Colors.white,
        shape: squircleBorder(
          radius: 60.r,
          side: const BorderSide(color: kBorderDefault, width: 1.5),
        ),
      ),
      child: Row(
        children: [
          if (card.image != null)
            SizedBox(
              width: iconSize,
              height: iconSize,
              child: VeganuaryImage(card.image!, fit: BoxFit.contain),
            )
          else if (card.emoji != null)
            SizedBox(
              width: iconSize,
              child: Text(
                card.emoji!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 96.sp),
              ),
            ),
          SizedBox(width: 51.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  container: true,
                  header: true,
                  child: Text(card.title, style: AppTextStyles.baloo22),
                ),
                SizedBox(height: 30.h),
                for (final bullet in card.bullets)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('•  ', style: _bodyStyle),
                      Expanded(child: VeganuaryRichText(bullet)),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
