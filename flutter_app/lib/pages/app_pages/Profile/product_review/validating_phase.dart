import 'dart:async';
import 'dart:convert';
import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vegan_app/services/language_service.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/e_number.dart';
import 'package:vegan_app/models/validator_product.dart';
import 'package:vegan_app/services/auth_service.dart';
import 'package:vegan_app/services/translation_service.dart';
import 'package:vegan_app/services/validator_service.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_shapes.dart';
import 'package:vegan_app/themes/app_spacing.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import 'package:vegan_app/widgets/shared/app_button.dart';
import 'package:vegan_app/widgets/shared/info_box.dart';
import 'constants.dart';
import 'problems.dart';
import 'shared_widgets.dart';
import 'brand_widgets.dart';
import 'package:vegan_app/widgets/shared/tap_area.dart';

// The API lock expires after 10 minutes without being renewed.
const _lockRenewInterval = Duration(minutes: 2);
// While someone else is on the product, check regularly if it's free again.
const _lockRetryInterval = Duration(seconds: 30);

class ValidatingPhase extends StatefulWidget {
  final ValidatorProduct product;
  final int current;
  final int total;
  final VoidCallback onComplete;
  final VoidCallback onSkip;
  final VoidCallback onQuit;
  final VoidCallback? onBack;

  const ValidatingPhase({
    super.key,
    required this.product,
    required this.current,
    required this.total,
    required this.onComplete,
    required this.onSkip,
    required this.onQuit,
    this.onBack,
  });

  @override
  State<ValidatingPhase> createState() => _ValidatingPhaseState();
}

class _ValidatingPhaseState extends State<ValidatingPhase> {
  // The product as reloaded from the API (the session list may be stale).
  late ValidatorProduct _product = widget.product;

  // While true, we are verifying the product is still untreated (CREATED)
  // and taking its lock before showing the form. If another contributor
  // already treated it, we skip to the next product without rendering it.
  bool _checkingTreated = true;

  // Validation lock, like the tool (useValidationLock): ours while we're on
  // the product, renewed regularly, released when leaving it. If another
  // contributor holds it, their lock is shown until it's freed.
  ProductLock? _lockHolder;
  bool _ownsLock = false;
  bool _locking = false;
  Timer? _lockTimer;
  late final AppLifecycleListener _lifecycle;
  bool _formStarted = false;

  OffProductData? _offData;
  bool _loadingOff = true;
  Map<String, ENumberItem> _eNumberLookup = {};

  // Translation
  String? _translatedIngredients;
  bool _translating = false;
  bool _showTranslated = false;

  // Form state: like the tool, an admin publishes straight away
  String _selectedState =
      AuthService.currentUser?.isAdmin == true ? 'PUBLISHED' : 'WAITING_PUBLISH';
  String? _selectedStatus;
  String _selectedType = 'FOOD';
  ValidatorBrand? _selectedBrand;
  String? _offBrandQuery;
  final ScrollController _scrollCtrl = ScrollController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _problemCtrl = TextEditingController();
  bool _biodynamic = false;
  bool _hasOldRecipe = false;
  bool _submitting = false;

  bool get _needsProblem =>
      _selectedStatus == 'NON_VEGAN' || _selectedStatus == 'MAYBE_VEGAN';

  bool get _statusLocked => maybeVeganOnlyStates.contains(_selectedState);

  final String _imageBaseUrl = 'https://321vegan-objects.s3.sbg.io.cloud.ovh.net/';

  @override
  void initState() {
    super.initState();
    _applyProduct(widget.product);
    // Back in the app (a suspended app doesn't renew its lock): take the
    // lock again at once, or check again if the product is free.
    _lifecycle = AppLifecycleListener(onResume: () {
      if (!_checkingTreated) _takeLock();
    });
    _start();
  }

  void _applyProduct(ValidatorProduct product) {
    _product = product;
    _selectedStatus = product.status;
    _selectedType = product.productType;
    _nameCtrl.text = product.name ?? '';
    _descCtrl.text = product.description ?? '';
    _problemCtrl.text = product.problemDescription ?? '';
    _selectedBrand = product.brand;
    _biodynamic = product.biodynamic;
    _hasOldRecipe = product.hasNonVeganOldReceipe ?? false;
  }

  Future<void> _start() async {
    if (!await _refreshProduct()) return;
    await _takeLock();
  }

  // Reload the product: if another contributor already treated it
  // (state != CREATED) since the session list was loaded, skip it. Returns
  // false when skipped. A failed reload (e.g. network) proceeds with the
  // session's copy rather than block a legitimate validation.
  Future<bool> _refreshProduct() async {
    final fresh = await ValidatorService.getProduct(widget.product.id);
    if (!mounted) return false;
    if (fresh != null && fresh.state != 'CREATED') {
      widget.onSkip();
      return false;
    }
    // Once shown, the form keeps what's been typed
    if (fresh != null && !_formStarted) setState(() => _applyProduct(fresh));
    return true;
  }

  // Take or renew the lock, then plan the next renewal (ours) or check
  // (someone else's).
  Future<void> _takeLock() async {
    if (_locking) return;
    _locking = true;
    _lockTimer?.cancel();
    final holder = await ValidatorService.lockProduct(widget.product.id);
    _locking = false;
    if (!mounted) {
      // We left the product while the lock was being taken
      if (holder == null) ValidatorService.unlockProduct(widget.product.id);
      return;
    }

    final wasHeld = _lockHolder != null;
    _ownsLock = holder == null;
    if (_ownsLock && wasHeld) {
      // Freed by the other contributor: reload what they may have done
      setState(() => _checkingTreated = true);
      if (!await _refreshProduct()) return;
    }
    setState(() {
      _lockHolder = holder;
      _checkingTreated = false;
    });
    if (_ownsLock && !_formStarted) {
      _formStarted = true;
      _loadENumbers();
      _fetchOff();
    }
    _lockTimer = Timer(
      _ownsLock ? _lockRenewInterval : _lockRetryInterval,
      _takeLock,
    );
  }

  // The API released our lock with the save (or the product is gone)
  void _lockReleased() {
    _ownsLock = false;
    _lockTimer?.cancel();
  }

  Future<void> _loadENumbers() async {
    final raw = await rootBundle.loadString('lib/assets/scanner/e_numbers.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final items = ENumberItem.fromJsonList(decoded);
    if (!mounted) return;
    setState(() {
      _eNumberLookup = {for (final item in items) item.eNumber.toUpperCase(): item};
    });
  }

  Future<void> _fetchOff() async {
    final data = await ValidatorService.fetchOffData(_product.ean);
    if (!mounted) return;

    // Like the tool: the brand typed by the user when sending the product
    // (stored as its description) first, then the Open Food Facts one.
    final userBrand = _product.description?.trim();
    ValidatorBrand? matchedBrand;
    if (_selectedBrand == null) {
      matchedBrand = await ValidatorService.findBrandLookalike(userBrand ?? '') ??
          await ValidatorService.findBrandLookalike(data.brandName ?? '');
      if (!mounted) return;
    }

    setState(() {
      _offData = data;
      _loadingOff = false;
      if (_nameCtrl.text.isEmpty && data.productName != null) {
        _nameCtrl.text = data.productName!;
      }
      // Picked by hand while we were searching: keep it
      if (_selectedBrand == null) {
        if (matchedBrand != null) {
          _selectedBrand = matchedBrand;
        } else {
          // No match: pre-fill the brand search and creation
          _offBrandQuery = data.brandName ??
              (userBrand?.isNotEmpty == true ? userBrand : null);
        }
      }
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _lockTimer?.cancel();
    if (_ownsLock) ValidatorService.unlockProduct(widget.product.id);
    _scrollCtrl.dispose();
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _problemCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_selectedStatus == null) {
      _showSnack(context.l10n.checkNeedStatus);
      return;
    }
    if (_needsProblem && _problemCtrl.text.trim().isEmpty) {
      _showSnack(context.l10n.checkNeedProblem);
      return;
    }
    if (_selectedStatus != 'NOT_FOUND' && _selectedBrand == null) {
      _showSnack(context.l10n.checkNeedBrand);
      return;
    }
    if (_selectedStatus != 'NOT_FOUND' && _nameCtrl.text.trim().isEmpty) {
      _showSnack(context.l10n.checkNeedName);
      return;
    }

    setState(() => _submitting = true);
    final result = await ValidatorService.validateProduct(
      id: _product.id,
      ean: _product.ean,
      state: _selectedState,
      status: _selectedStatus!,
      productType: _selectedType,
      name: _nameCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      brandId: _selectedBrand?.id,
      problemDescription: _needsProblem ? _problemCtrl.text.trim() : null,
      biodynamic: _biodynamic,
      hasNonVeganOldRecipe: _hasOldRecipe,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (result.ok) {
      _lockReleased();
      widget.onComplete();
    } else if (result.lockedBy != null) {
      // Our lock expired (app left in the background) and someone took it
      _showSnack(
        context.l10n.checkLockedBy(result.lockedBy!.lockedBy),
        isError: true,
      );
      _takeLock();
    } else {
      _showSnack(context.l10n.checkSaveFailed, isError: true);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      builder: (ctx) => Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            Container(color: Colors.black.withValues(alpha: 0.7)),
            Center(
              child: Container(
                margin: EdgeInsets.symmetric(horizontal: 40.w),
                padding: EdgeInsets.all(32.w),
                decoration: ShapeDecoration(
                  color: Colors.white,
                  shape: squircleBorder(radius: 28.r),
                  shadows: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 40,
                      offset: const Offset(0, 20),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 160.w,
                      height: 160.w,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: kSemanticError.withValues(alpha: 0.1),
                        border: Border.all(color: kSemanticError.withValues(alpha: 0.3), width: 3),
                      ),
                      child: Icon(Icons.delete_outline, size: 80.sp, color: kSemanticError),
                    ),
                    SizedBox(height: 28.h),
                    Text(
                      context.l10n.checkDeleteTitle,
                      style: TextStyle(
                        fontSize: 52.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[900],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      context.l10n.checkDeleteMessage(_product.name ?? _product.ean),
                      style: TextStyle(fontSize: 40.sp, color: Colors.grey[600]),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 36.h),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.symmetric(vertical: 18.h),
                              shape: squircleBorder(radius: 16.r),
                            ),
                            child: Text(context.l10n.commonCancel,
                                style: TextStyle(fontSize: 42.sp, fontWeight: FontWeight.w600)),
                          ),
                        ),
                        SizedBox(width: 16.w),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: kSemanticError,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.symmetric(vertical: 18.h),
                              shape: squircleBorder(radius: 16.r),
                              elevation: 0,
                            ),
                            child: Text(context.l10n.commonDelete,
                                style: TextStyle(fontSize: 42.sp, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ) ?? false;

    if (!confirmed || !mounted) return;

    setState(() => _submitting = true);
    final ok = await ValidatorService.deleteProduct(_product.id);

    if (!mounted) return;
    setState(() => _submitting = false);

    if (ok) {
      _lockReleased();
      widget.onComplete();
    } else {
      _showSnack(context.l10n.checkDeleteFailed, isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? kSemanticError : Colors.grey[800],
    ));
  }

  void _showZoomableImage(BuildContext context, String url) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 0.5,
              maxScale: 5.0,
              child: Center(
                child: CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.contain,
                  errorWidget: (_, __, ___) =>
                      Icon(Icons.image_not_supported, color: Colors.grey[600], size: 60),
                ),
              ),
            ),
            Positioned(
              top: 16,
              right: 16,
              child: TapArea(
                label: context.l10n.commonClose,
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(8),
                  child: const Icon(Icons.close, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingTreated) {
      return const Center(child: CircularProgressIndicator());
    }

    final percent = widget.total > 0 ? (widget.current + 1) / widget.total : 0.0;

    if (_lockHolder != null) {
      return Column(
        children: [
          _buildProgressBar(percent),
          Expanded(child: _buildLocked(_lockHolder!)),
        ],
      );
    }

    return Column(
      children: [
        _buildProgressBar(percent),
        Expanded(
          child: SingleChildScrollView(
            controller: _scrollCtrl,
            padding: EdgeInsets.all(24.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildProductInfo(),
                SizedBox(height: 20.h),
                _buildOffInfo(),
                SizedBox(height: 20.h),
                _buildValidationForm(),
                SizedBox(height: 32.h),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressBar(double percent) {
    return Container(
      color: Colors.white,
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 14.h),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.checkProgress(widget.current + 1, widget.total),
                style: TextStyle(fontSize: 38.sp, color: Colors.grey[600]),
              ),
              Row(
                children: [
                  if (widget.onBack != null) ...[
                    _HeaderButton(label: context.l10n.checkPrevious, color: Colors.grey[500]!, onTap: widget.onBack!),
                    SizedBox(width: 12.w),
                  ],
                  _HeaderButton(label: context.l10n.checkSkip, color: Colors.grey[600]!, onTap: widget.onSkip),
                  SizedBox(width: 12.w),
                  _HeaderButton(label: context.l10n.checkQuit, color: kSemanticError, onTap: widget.onQuit),
                ],
              ),
            ],
          ),
          SizedBox(height: 10.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(8.r),
            child: LinearProgressIndicator(
              value: percent,
              minHeight: 8.h,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(
                Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Shown instead of the product while another contributor verifies it
  // (tool: ProductLockedBox). It comes back on its own once freed.
  Widget _buildLocked(ProductLock lock) {
    final since = lock.lockedAt != null
        ? context.l10n.checkSince(DateFormat(
                LanguageService.isEnglish ? 'HH:mm' : "HH'h'mm")
            .format(lock.lockedAt!))
        : context.l10n.checkNow;
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: AppSpacing.section,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.checkLockedTitle(lock.lockedBy),
            style: AppTextStyles.baloo22.copyWith(color: kTextPrimary),
          ),
          SizedBox(height: AppSpacing.afterTitle),
          InfoBox(
            symbol: '!',
            text: context.l10n.checkLockedMessage(lock.lockedBy, since),
          ),
          SizedBox(height: AppSpacing.section),
          Center(
            child: AppButton(
              label: context.l10n.checkSkipNext,
              onPressed: widget.onSkip,
              backgroundColor: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductInfo() {
    final product = _product;
    return buildReviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TapArea(
            label: context.l10n.checkCopyBarcodeSpoken(product.ean.split('').join(' ')),
            onTap: () {
              Clipboard.setData(ClipboardData(text: product.ean));
              _showSnack(context.l10n.checkBarcodeCopied(product.ean));
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  product.ean,
                  style: TextStyle(
                    fontSize: 36.sp,
                    color: Colors.grey[500],
                    fontFamily: 'monospace',
                  ),
                ),
                SizedBox(width: 8.w),
                Icon(Icons.copy, size: 34.sp, color: Colors.grey[400]),
              ],
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            product.name ?? context.l10n.checkNoName,
            style: TextStyle(
              fontSize: 50.sp,
              fontWeight: FontWeight.bold,
              color: Colors.grey[800],
            ),
          ),
          if (product.image != null) ...[
            SizedBox(height: 14.h),
            TapArea(
              label: context.l10n.checkSeeImage,
              onTap: () => _showZoomableImage(context, '$_imageBaseUrl${product.image}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipSmoothRect(
                    radius: squircleRadius(10.r),
                    child: CachedNetworkImage(
                      imageUrl: '$_imageBaseUrl${product.image}',
                      width: double.infinity,
                      height: 220.h,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) =>
                          Icon(Icons.image_not_supported, color: Colors.grey[300]),
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.zoom_in, size: 30.sp, color: Colors.grey[400]),
                      SizedBox(width: 4.w),
                      Text(
                        context.l10n.checkTapImage,
                        style: TextStyle(fontSize: 32.sp, color: Colors.grey[400]),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          SizedBox(height: 12.h),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
            decoration: ShapeDecoration(
              color: statusColor(product.status).withValues(alpha: 0.12),
              shape: squircleBorder(radius: 20.r),
            ),
            child: Text(
              context.l10n.checkReportedAs(statusLabel(product.status)),
              style: TextStyle(
                fontSize: 36.sp,
                fontWeight: FontWeight.w600,
                color: statusColor(product.status),
              ),
            ),
          ),
          SizedBox(height: 12.h),
          OutlinedButton.icon(
            onPressed: () => launchUrl(
              Uri.parse('https://www.google.com/search?q=${product.ean}'),
              mode: LaunchMode.externalApplication,
            ),
            icon: Image.asset(
              'lib/assets/images/icons/search-line.webp',
              width: 40.sp,
              height: 40.sp,
              color: Colors.white,
              colorBlendMode: BlendMode.srcIn,
            ),
            label: Text(context.l10n.checkGoogle, style: TextStyle(fontSize: 38.sp)),
            style: OutlinedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
              side: BorderSide(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.4)),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
              shape: squircleBorder(radius: 20.r),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _translateIngredients(String text) async {
    setState(() => _translating = true);
    final translated = await TranslationService.toFrench(text);
    if (!mounted) return;
    setState(() {
      _translatedIngredients = translated;
      _showTranslated = translated != null;
      _translating = false;
    });
  }

  Widget _buildOffInfo() {
    const offBg = Color(0xFFF0F4FF);

    if (_loadingOff) {
      return buildReviewCard(
        backgroundColor: offBg,
        child: Row(
          children: [
            SizedBox(
              width: 20.w,
              height: 20.w,
              child: const CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 16.w),
            Text(context.l10n.checkOffLoading,
                style: TextStyle(fontSize: 38.sp, color: Colors.grey[500])),
          ],
        ),
      );
    }

    final off = _offData;
    if (off == null ||
        (off.productName == null &&
            off.brandName == null &&
            off.ingredients == null &&
            off.imageUrl == null)) {
      return buildReviewCard(
        backgroundColor: offBg,
        child: Row(
          children: [
            Icon(Icons.info_outline, size: 44.sp, color: Colors.grey[400]),
            SizedBox(width: 12.w),
            Text(context.l10n.checkOffNone,
                style: TextStyle(fontSize: 38.sp, color: Colors.grey[500])),
          ],
        ),
      );
    }

    return buildReviewCard(
      backgroundColor: offBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline,
                  size: 44.sp, color: Theme.of(context).colorScheme.primary),
              SizedBox(width: 12.w),
              Text(
                context.l10n.checkOffTitle,
                style: TextStyle(
                    fontSize: 44.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800]),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          if (off.imageUrl != null)
            Center(
              child: ClipSmoothRect(
                radius: squircleRadius(10.r),
                child: CachedNetworkImage(
                  imageUrl: off.imageUrl!,
                  height: 200.h,
                  fit: BoxFit.contain,
                  errorWidget: (_, __, ___) => const SizedBox(),
                ),
              ),
            ),
          if (off.imageUrl != null) SizedBox(height: 16.h),
          if (off.productName != null) ...[
            _offRow(context.l10n.formName, off.productName!),
            SizedBox(height: 8.h),
          ],
          if (off.brandName != null) ...[
            _offRow(context.l10n.sendBrandHint, off.brandName!),
            SizedBox(height: 8.h),
          ],
          if (off.ingredients != null) ...[
            _buildHighlightedIngredients(off.ingredients!),
            SizedBox(height: 8.h),
          ],
          if (off.additives.isNotEmpty) ...[
            _buildAdditiveChips(off.additives),
          ],
        ],
      ),
    );
  }

  Widget _offRow(String label, String value, {bool multiLine = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 36.sp, fontWeight: FontWeight.w600, color: Colors.black)),
        SizedBox(height: 4.h),
        Text(
          value,
          style: TextStyle(fontSize: 38.sp, color: Colors.grey[800]),
          maxLines: multiLine ? 6 : 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildHighlightedIngredients(String text) {
    const red = Color(0xFFC62828);
    const orange = Color(0xFFF57C00);

    final displayText = _showTranslated && _translatedIngredients != null
        ? _translatedIngredients!
        : text;

    // Build (keyword, color) pairs sorted longest-first so "arômes naturels"
    // matches before "arômes" in the combined regex.
    final patterns = [
      for (final k in nonVeganIngredientKeywords) (k, red),
      for (final k in maybeVeganIngredientKeywords) (k, orange),
    ]..sort((a, b) => b.$1.length.compareTo(a.$1.length));

    final regexStr = patterns.map((p) => RegExp.escape(p.$1)).join('|');
    final regex = RegExp(regexStr, caseSensitive: false);

    final spans = <TextSpan>[];
    int lastEnd = 0;

    for (final match in regex.allMatches(displayText)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(
          text: displayText.substring(lastEnd, match.start),
          style: TextStyle(fontSize: 38.sp, color: Colors.grey[800]),
        ));
      }
      final matched = match.group(0)!;
      final matchedLower = matched.toLowerCase();
      Color matchColor = orange;
      for (final p in patterns) {
        if (p.$1.toLowerCase() == matchedLower) {
          matchColor = p.$2;
          break;
        }
      }
      spans.add(TextSpan(
        text: matched,
        style: TextStyle(
          fontSize: 38.sp,
          fontWeight: FontWeight.bold,
          color: matchColor,
          backgroundColor: matchColor.withValues(alpha: 0.12),
        ),
      ));
      lastEnd = match.end;
    }

    if (lastEnd < displayText.length) {
      spans.add(TextSpan(
        text: displayText.substring(lastEnd),
        style: TextStyle(fontSize: 38.sp, color: Colors.grey[800]),
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(context.l10n.checkIngredients,
                style: TextStyle(
                    fontSize: 36.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black)),
            const Spacer(),
            if (_translating)
              SizedBox(
                width: 18.w,
                height: 18.w,
                child: const CircularProgressIndicator(strokeWidth: 2),
              )
            else if (_translatedIngredients != null)
              TapArea(
                onTap: () => setState(() => _showTranslated = !_showTranslated),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: ShapeDecoration(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                    shape: squircleBorder(
                      radius: 20.r,
                      side: BorderSide(
                          color: Theme.of(context)
                              .colorScheme
                              .primary
                              .withValues(alpha: 0.3)),
                    ),
                  ),
                  child: Text(
                    _showTranslated ? context.l10n.checkOriginal : context.l10n.checkTranslation,
                    style: TextStyle(
                        fontSize: 36.sp,
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              )
            else
              TapArea(
                onTap: () => _translateIngredients(text),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: ShapeDecoration(
                    color: Colors.grey[100],
                    shape: squircleBorder(
                      radius: 20.r,
                      side: BorderSide(color: Colors.grey[300]!),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.translate,
                          size: 28.sp, color: Colors.grey[600]),
                      SizedBox(width: 4.w),
                      Text(context.l10n.checkTranslate,
                          style: TextStyle(
                              fontSize: 36.sp, color: Colors.grey[600])),
                    ],
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: 4.h),
        RichText(
          maxLines: 10,
          overflow: TextOverflow.ellipsis,
          text: TextSpan(children: spans),
        ),
      ],
    );
  }

  Color _additiveColor(String eNumber) {
    final item = _eNumberLookup[eNumber];
    if (item == null) return Colors.grey[600]!;
    switch (item.state) {
      case 'carniste':
        return kSemanticError;
      case 'Ça dépend':
        return const Color(0xFFF57C00);
      case 'vegan':
        return kSemanticSuccess;
      default:
        return Colors.grey[600]!;
    }
  }

  Widget _buildAdditiveChips(List<String> additives) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.l10n.checkAdditives,
            style: TextStyle(
                fontSize: 36.sp, fontWeight: FontWeight.w600, color: Colors.black)),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 6.w,
          runSpacing: 6.h,
          children: additives.map((e) {
            final upper = e.toUpperCase();
            final color = _additiveColor(upper);
            return TapArea(
              onTap: () => _showAdditiveDialog(upper),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: ShapeDecoration(
                  color: color.withValues(alpha: 0.1),
                  shape: squircleBorder(
                    radius: 8.r,
                    side: BorderSide(color: color.withValues(alpha: 0.4)),
                  ),
                ),
                child: Text(upper,
                    style: TextStyle(
                        fontSize: 32.sp, fontWeight: FontWeight.bold, color: color)),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  void _showAdditiveDialog(String eNumber) {
    final item = _eNumberLookup[eNumber];
    final english = LanguageService.isEnglish;
    final description = item?.displayDescription(english: english) ?? '';
    final stateColor = _additiveColor(eNumber);
    final stateLabel = item == null
        ? context.l10n.checkUnknown
        : switch (item.state) {
            'vegan' => context.l10n.statusVegan,
            'carniste' => context.l10n.statusNotVegan,
            'Ça dépend' => context.l10n.checkAdditiveDepends,
            _ => item.state,
          };

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: squircleBorder(radius: 16.r),
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(eNumber,
                      style: TextStyle(
                          fontSize: 52.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[800])),
                  const Spacer(),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
                    decoration: ShapeDecoration(
                      color: stateColor.withValues(alpha: 0.1),
                      shape: squircleBorder(
                        radius: 20.r,
                        side: BorderSide(color: stateColor.withValues(alpha: 0.4)),
                      ),
                    ),
                    child: Text(stateLabel,
                        style: TextStyle(
                            fontSize: 30.sp,
                            fontWeight: FontWeight.w600,
                            color: stateColor)),
                  ),
                ],
              ),
              if (item != null) ...[
                SizedBox(height: 10.h),
                Text(item.displayName(english: english),
                    style: TextStyle(
                        fontSize: 38.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[800])),
                if (item.alternativeNames.isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Text(item.alternativeNames.join(', '),
                      style: TextStyle(fontSize: 30.sp, color: Colors.grey[500])),
                ],
                if (description.isNotEmpty) ...[
                  SizedBox(height: 12.h),
                  Text(description,
                      style: TextStyle(fontSize: 32.sp, color: Colors.grey[700])),
                ],
              ] else ...[
                SizedBox(height: 8.h),
                Text(context.l10n.checkAdditiveNone,
                    style: TextStyle(fontSize: 32.sp, color: Colors.grey[500])),
              ],
              SizedBox(height: 20.h),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(context.l10n.commonClose,
                      style: TextStyle(fontSize: 36.sp)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildValidationForm() {
    final primary = Theme.of(context).colorScheme.primary;
    return buildReviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 56.w,
                height: 56.w,
                decoration: ShapeDecoration(
                  color: primary.withValues(alpha: 0.1),
                  shape: squircleBorder(radius: 14.r),
                ),
                child: Icon(Icons.task_alt_outlined, size: 44.sp, color: primary),
              ),
              SizedBox(width: 14.w),
              Text(context.l10n.checkFormTitle,
                  style: TextStyle(
                      fontSize: 48.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[800])),
            ],
          ),

          Divider(color: Colors.grey[200], height: 40.h),

          // ── State ──
          _formLabel(context.l10n.checkState, required: true),
          SizedBox(height: 12.h),
          Wrap(
            spacing: 10.w,
            runSpacing: 10.h,
            children: productStates
                .where((s) =>
                    !s.adminOnly || AuthService.currentUser?.isAdmin == true)
                .map((s) {
              final selected = _selectedState == s.value;
              return TapArea(
                selected: selected,
                onTap: () => setState(() {
                  _selectedState = s.value;
                  if (maybeVeganOnlyStates.contains(s.value)) {
                    _selectedStatus = 'MAYBE_VEGAN';
                  }
                  // "Cosmétique à vérif" only concerns cosmetics
                  if (s.value == 'TO_INVESTIGATE') _selectedType = 'COSMETIC';
                }),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 12.h),
                  decoration: ShapeDecoration(
                    color: selected ? s.color.withValues(alpha: 0.12) : Colors.grey[100],
                    shape: squircleBorder(
                      radius: 24.r,
                      side: BorderSide(
                        color: selected ? s.color : Colors.grey[300]!,
                        width: selected ? 2 : 1,
                      ),
                    ),
                  ),
                  child: Text(s.label,
                      style: TextStyle(
                        fontSize: 38.sp,
                        fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                        color: selected ? s.color : Colors.grey[600],
                      )),
                ),
              );
            }).toList(),
          ),

          Divider(color: Colors.grey[100], height: 40.h),

          // ── Status ──
          _formLabel(context.l10n.checkStatus, required: true),
          SizedBox(height: 12.h),
          Wrap(
            spacing: 10.w,
            runSpacing: 10.h,
            children: productReviewStatuses.map((s) {
              final selectable = !_statusLocked || s.value == 'MAYBE_VEGAN';
              final selected = _selectedStatus == s.value;
              return TapArea(
                selected: selected,
                onTap: selectable ? () => setState(() => _selectedStatus = s.value) : null,
                child: Opacity(
                  opacity: selectable ? 1.0 : 0.35,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 12.h),
                    decoration: ShapeDecoration(
                      color: selected ? s.color.withValues(alpha: 0.12) : Colors.grey[100],
                      shape: squircleBorder(
                        radius: 24.r,
                        side: BorderSide(
                          color: selected ? s.color : Colors.grey[300]!,
                          width: selected ? 2 : 1,
                        ),
                      ),
                    ),
                    child: Text(s.label,
                        style: TextStyle(
                          fontSize: 38.sp,
                          fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                          color: selected ? s.color : Colors.grey[600],
                        )),
                  ),
                ),
              );
            }).toList(),
          ),

          Divider(color: Colors.grey[100], height: 40.h),

          // ── Type ──
          _formLabel(context.l10n.checkType, required: true),
          SizedBox(height: 12.h),
          Wrap(
            spacing: 10.w,
            runSpacing: 10.h,
            children: productTypes.map((t) {
              final selected = _selectedType == t.value;
              return TapArea(
                selected: selected,
                onTap: () => setState(() => _selectedType = t.value),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 12.h),
                  decoration: ShapeDecoration(
                    color: selected ? t.color.withValues(alpha: 0.12) : Colors.grey[100],
                    shape: squircleBorder(
                      radius: 24.r,
                      side: BorderSide(
                        color: selected ? t.color : Colors.grey[300]!,
                        width: selected ? 2 : 1,
                      ),
                    ),
                  ),
                  child: Text(t.label,
                      style: TextStyle(
                        fontSize: 38.sp,
                        fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                        color: selected ? t.color : Colors.grey[600],
                      )),
                ),
              );
            }).toList(),
          ),

          Divider(color: Colors.grey[100], height: 40.h),

          // ── Brand ──
          _formLabel(context.l10n.sendBrandHint, required: _selectedStatus != 'NOT_FOUND'),
          SizedBox(height: 12.h),
          BrandSelect(
            key: ValueKey('${_selectedBrand?.id ?? ""}|${_offBrandQuery ?? ""}'),
            initialBrand: _selectedBrand,
            initialQuery: _offBrandQuery,
            onSelected: (brand) => setState(() => _selectedBrand = brand),
          ),
          SizedBox(height: 8.h),
          Text(context.l10n.checkBrandUnknown,
              style: TextStyle(fontSize: 32.sp, color: Colors.grey[500])),
          if (_selectedBrand?.background != null &&
              _selectedBrand!.background!.isNotEmpty) ...[
            SizedBox(height: 12.h),
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: ShapeDecoration(
                color: const Color(0xFF1565C0).withValues(alpha: 0.07),
                shape: squircleBorder(
                  radius: 12.r,
                  side: BorderSide(
                      color: const Color(0xFF1565C0).withValues(alpha: 0.3)),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline,
                      size: 38.sp, color: const Color(0xFF1565C0)),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedBrand!.backgroundParentName != null
                              ? context.l10n.checkParentAnswer(_selectedBrand!.backgroundParentName.toString())
                              : context.l10n.checkBrandAnswer(_selectedBrand!.name),
                          style: TextStyle(
                              fontSize: 34.sp,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1565C0)),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          _selectedBrand!.background!,
                          style: TextStyle(
                              fontSize: 34.sp, color: Colors.grey[700]),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          Divider(color: Colors.grey[100], height: 40.h),

          // ── Name --
          _formLabel(context.l10n.sendNameHint, required: _selectedStatus != 'NOT_FOUND'),
          SizedBox(height: 12.h),
          TextField(
            controller: _nameCtrl,
            decoration: _inputDecoration(context.l10n.sendNameHint),
            style: TextStyle(fontSize: 38.sp),
          ),

          Divider(color: Colors.grey[100], height: 40.h),

          // ── Description ──
          _formLabel(context.l10n.formDescription),
          SizedBox(height: 12.h),
          TextField(
            controller: _descCtrl,
            minLines: 2,
            maxLines: 4,
            decoration: _inputDecoration(
                context.l10n.checkDescriptionHint),
            style: TextStyle(fontSize: 38.sp),
          ),

          // ── Problème (conditionnel) ──
          if (_needsProblem) ...[
            Divider(color: Colors.grey[100], height: 40.h),
            if (_selectedStatus == 'NON_VEGAN')
              _formLabel(context.l10n.checkWhyNotVegan, required: true),
            if (_selectedStatus == 'MAYBE_VEGAN')
              _formLabel(context.l10n.checkWhyContact, required: true),
            SizedBox(height: 12.h),
            TextField(
              controller: _problemCtrl,
              minLines: 2,
              maxLines: 4,
              onChanged: (_) => setState(() {}),
              decoration: _inputDecoration(
                  context.l10n.checkWhyHint),
              style: TextStyle(fontSize: 38.sp),
            ),
            SizedBox(height: 12.h),
            _buildIngredientChips(),
          ],

          Divider(color: Colors.grey[100], height: 40.h),

          // ── Autres informations ──
          _formLabel(context.l10n.checkOther),
          SizedBox(height: 4.h),
          SwitchListTile(
            value: _biodynamic,
            onChanged: (v) => setState(() => _biodynamic = v),
            title: Text(context.l10n.checkBiodynamic,
                style: TextStyle(fontSize: 40.sp, color: Colors.grey[800])),
            activeThumbColor: Theme.of(context).colorScheme.primary,
            contentPadding: EdgeInsets.zero,
            dense: true,
          ),
          SwitchListTile(
            value: _hasOldRecipe,
            onChanged: (v) => setState(() => _hasOldRecipe = v),
            title: Text(context.l10n.checkOldRecipe,
                style: TextStyle(fontSize: 40.sp, color: Colors.grey[800])),
            activeThumbColor: Theme.of(context).colorScheme.primary,
            contentPadding: EdgeInsets.zero,
            dense: true,
          ),

          SizedBox(height: 28.h),

          // ── Submit ──
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? SizedBox(
                      height: 24.h,
                      width: 24.h,
                      child: const CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : Icon(Icons.save_outlined, size: 56.sp),
              label: Text(context.l10n.commonSave,
                  style: TextStyle(fontSize: 44.sp, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 18.h),
                shape: squircleBorder(radius: 14.r),
              ),
            ),
          ),

          SizedBox(height: 12.h),

          // ── Delete ──
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _submitting ? null : _delete,
              icon: Icon(Icons.delete_outline, size: 52.sp),
              label: Text(context.l10n.checkDelete,
                  style: TextStyle(fontSize: 40.sp, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                foregroundColor: kSemanticError,
                side: BorderSide(color: kSemanticError.withValues(alpha: 0.5)),
                padding: EdgeInsets.symmetric(vertical: 16.h),
                shape: squircleBorder(radius: 14.r),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _formLabel(String text, {bool required = false}) {
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 4.w,
          height: 28.h,
          decoration: BoxDecoration(
            color: primary,
            borderRadius: BorderRadius.circular(2.r),
          ),
        ),
        SizedBox(width: 10.w),
        Text(text,
            style: TextStyle(
                fontSize: 40.sp,
                fontWeight: FontWeight.w700,
                color: Colors.grey[800])),
        if (required) ...[
          SizedBox(width: 4.w),
          Text('*',
              style: TextStyle(
                  fontSize: 40.sp,
                  color: kSemanticError,
                  fontWeight: FontWeight.bold)),
        ],
      ],
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 36.sp, color: Colors.grey[400]),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: Colors.grey[300]!),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: Colors.grey[200]!),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
      filled: true,
      fillColor: Colors.grey[50],
    );
  }

  // Problem chips of the product type (tool: ProblemBox). They read the
  // text, so they stay in sync when it's typed by hand.
  Widget _buildIngredientChips() {
    return Wrap(
      spacing: 8.w,
      runSpacing: 8.h,
      children: problemsFor(_selectedType).map((ingredient) {
        final active = hasProblem(_problemCtrl.text, ingredient);
        return TapArea(
          selected: active,
          onTap: () => setState(() {
            _problemCtrl.text = toggleProblem(_problemCtrl.text, ingredient);
          }),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
            decoration: ShapeDecoration(
              color: active
                  ? const Color(0xFFC62828)
                  : const Color(0xFFC62828).withValues(alpha: 0.12),
              shape: squircleBorder(
                radius: 20.r,
                side: BorderSide(
                  color: const Color(0xFFC62828).withValues(alpha: active ? 1.0 : 0.4),
                  width: 1.5,
                ),
              ),
            ),
            child: Text(
              ingredient.toUpperCase(),
              style: TextStyle(
                fontSize: 32.sp,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : const Color(0xFFC62828),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

}

class _HeaderButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _HeaderButton({required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TapArea(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
        decoration: ShapeDecoration(
          color: color.withValues(alpha: 0.1),
          shape: squircleBorder(
            radius: 20.r,
            side: BorderSide(color: color.withValues(alpha: 0.4)),
          ),
        ),
        child: Text(label,
            style: TextStyle(fontSize: 36.sp, fontWeight: FontWeight.w600, color: color)),
      ),
    );
  }
}
