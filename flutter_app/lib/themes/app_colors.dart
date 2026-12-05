import 'package:flutter/material.dart';

/// Fixed brand colors from the Figma redesign that live outside the
/// seasonal-theme system (the seasonal themes only swap the primary
/// green and the page background).
///
/// "Color/Secondary/Default" in Figma — yellow accent used for secondary
/// call-to-action buttons (B12 intake, "Voir plus" on promos,
/// "Découvrir les offres", account deletion) and tag/banner borders.
const Color kAccentYellow = Color(0xFFF5BC28);

/// "Color/Secondary/Tag" in Figma — pale yellow background for tags
/// (code pills) and the B12 reminder banner.
const Color kSecondaryTag = Color(0xFFFFF8E4);

/// "Color/Primary/Tag" in Figma — pale green background for the selected
/// state of category chips (product search page).
const Color kPrimaryTag = Color(0xFFDCF0EA);

/// Default page background gradient ("Background/Shade" in Figma).
const Color kBackgroundGradientTop = Color(0xFFF7E9CC);
const Color kBackgroundGradientBottom = Color(0xFFFAF8F3);

/// "Text/Primary" in Figma — near-black used for titles.
const Color kTextPrimary = Color(0xFF313337);

/// "Border/Default" in Figma — 1px hairline on white cards.
const Color kBorderDefault = Color(0xFFE7E5E1);

/// Locked / not-yet states (Veganuary): fill of a locked coin, ring track,
/// unticked day dot, bubble outline.
const Color kLockedFill = Color(0xFFE5E5E5);

/// Darker edge of a [kLockedFill] shape (side of a locked coin).
const Color kLockedEdge = Color(0xFFC4C4C4);

/// Icon or label drawn on a [kLockedFill] shape ("DEMAIN").
const Color kLockedContent = Color(0xFFA3A3A3);

/// "Color/Semantic/Error" in Figma — errors, destructive actions, "non-végane"/
/// "à éviter" states. Use instead of ad-hoc `Colors.red*`.
const Color kSemanticError = Color(0xFFD6484B);

/// "Color/Semantic/Success" in Figma — success states, "vegan" confirmation.
/// Use instead of ad-hoc `Colors.green*`.
const Color kSemanticSuccess = Color(0xFF15866E);

/// Between the two: half right (a Veganuary quiz answer). Darker than
/// [kVeganOptionsOrange] to stay readable as text.
const Color kSemanticWarning = Color(0xFFC2620E);

/// Green of the app logo: tints the Android notification icon. Same value
/// as `notification_accent` in android/app/src/main/res/values/colors.xml
/// (server pushes).
const Color kLogoGreen = Color(0xFF15866E);

/// Blue of the international symbol of access (♿), behind the wheelchair
/// of the restaurant page's accessibility button.
const Color kAccessibilityBlue = Color(0xFF1F6FD1);

/// Map pins of places with vegan options (not 100 % vegan, which are
/// [kSemanticSuccess]).
const Color kVeganOptionsOrange = Color(0xFFF0892A);

/// Wheat brown of the "Options sans gluten" tags.
const Color kGlutenFreeBrown = Color(0xFF8B5E34);

/// Inks of the post stamps on the rat's box, one more each day of the
/// course's second week (the app's own stamp in [kLogoGreen]).
const Color kStampInkBlack = Color(0xFF2E2A2B);
const Color kStampInkRed = Color(0xFFC7352F);
const Color kStampInkBlue = Color(0xFF2C5BA8);
const Color kStampInkViolet = Color(0xFF6A3D9A);

/// Dark green gradient for the first-launch welcome screen
/// ("Rejoignez une communauté"), distinct from the app's default cream
/// [kBackgroundGradientTop]/[kBackgroundGradientBottom].
const Color kOnboardingGradientTop = Color(0xFF15866E);
const Color kOnboardingGradientBottom = Color(0xFF15866E);
