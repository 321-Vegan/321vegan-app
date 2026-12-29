import 'package:vegan_app/services/language_service.dart';
import 'package:intl/intl.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'veganuary/veganuary_rat.dart';

class Badge {
  final String id;
  final String name;

  /// [name] for screen readers, when it can't be read as is ("Débutant·e").
  final String? spokenName;
  final String description;
  final String iconPath;
  final BadgeType type;
  final int requirement;

  const Badge({
    required this.id,
    required this.name,
    this.spokenName,
    required this.description,
    required this.iconPath,
    required this.type,
    required this.requirement,
  });

  /// [courseWeeks]: weeks of the Parcours 321 Vegan done.
  bool isUnlocked({
    required int productsSent,
    required DateTime? veganSince,
    required int supporterLevel,
    required int errorSolved,
    int courseWeeks = 0,
  }) {
    switch (type) {
      case BadgeType.productsSent:
        return productsSent >= requirement;
      case BadgeType.veganYears:
        if (veganSince == null) return false;
        final years = DateTime.now().difference(veganSince).inDays ~/ 365;
        return years >= requirement;
      case BadgeType.supporter:
        return supporterLevel >= requirement;
      case BadgeType.errorReport:
        return errorSolved >= requirement;
      case BadgeType.veganuaryCourse:
        return courseWeeks >= requirement;
    }
  }

  /// For screen readers, as the grid only shows an image:
  /// "Légende, verrouillé. 500 produits envoyés".
  String spokenLabel({required bool isUnlocked}) =>
      '${isUnlocked ? l10n.unlockedSpoken(spokenName ?? name) : l10n.lockedSpoken(spokenName ?? name)}. '
      '$description';

  /// Its image: the course's one evolves with the weeks done.
  String icon({int courseWeeks = 0}) => type == BadgeType.veganuaryCourse
      ? VeganuaryRat.image(courseWeeks)
      : iconPath;

  /// Progress toward unlocking this badge, from 0.0 to 1.0
  double getProgress({
    required int productsSent,
    required DateTime? veganSince,
    required int supporterLevel,
    required int errorSolved,
    int courseWeeks = 0,
  }) {
    double ratio;
    switch (type) {
      case BadgeType.productsSent:
        ratio = productsSent / requirement;
        break;
      case BadgeType.veganYears:
        if (veganSince == null) return 0.0;
        final days = DateTime.now().difference(veganSince).inDays;
        ratio = days / (requirement * 365);
        break;
      case BadgeType.supporter:
        ratio = supporterLevel / requirement;
        break;
      case BadgeType.errorReport:
        ratio = errorSolved / requirement;
        break;
      // Up to the last stage, past its unlocking
      case BadgeType.veganuaryCourse:
        ratio = courseWeeks / VeganuaryRat.stages;
        break;
    }
    return ratio.clamp(0.0, 1.0);
  }

  /// Short progress label like "37 / 50", or null for badge types
  /// where a counter doesn't make sense (e.g. supporter)
  String? getProgressText({
    required int productsSent,
    required DateTime? veganSince,
    required int supporterLevel,
    required int errorSolved,
    int courseWeeks = 0,
  }) {
    switch (type) {
      case BadgeType.productsSent:
        return '$productsSent / $requirement';
      case BadgeType.veganYears:
        if (veganSince == null) return null;
        final years = DateTime.now().difference(veganSince).inDays / 365;
        final current = years >= requirement
            ? '$requirement'
            : NumberFormat('0.0', LanguageService.formatLocale).format(years);
        return l10n.badgeProgressYears(current, requirement);
      case BadgeType.supporter:
        return null;
      case BadgeType.errorReport:
        return '$errorSolved / $requirement';
      case BadgeType.veganuaryCourse:
        return l10n.badgeProgressWeeks(courseWeeks, VeganuaryRat.stages);
    }
  }

  String getRequirementText() {
    switch (type) {
      case BadgeType.productsSent:
        if (requirement == 1) {
          return l10n.badgeNeedFirstProduct;
        }
        return l10n.badgeNeedProducts(requirement);
      case BadgeType.veganYears:
        if (requirement == 1) {
          return l10n.badgeNeedYear;
        }
        return l10n.badgeNeedYears(requirement);
      case BadgeType.supporter:
        if (requirement == 1) {
          return l10n.badgeNeedSupport;
        }
        return l10n.badgeNeedSupportLevel(requirement);
      case BadgeType.errorReport:
        if (requirement == 1) {
          return l10n.badgeNeedReport;
        }
        return l10n.badgeNeedReports(requirement);
      case BadgeType.veganuaryCourse:
        return l10n.badgeNeedCourse;
    }
  }
}

enum BadgeType {
  productsSent,
  veganYears,
  supporter,
  errorReport,

  /// A single badge that evolves: the course's rat.
  veganuaryCourse,
}

// Predefined badges
class Badges {
  // Using partner logos as temporary badge icons
  /// A getter: the names are in the app's current language.
  static List<Badge> get all => [
        // Supporter badges
        Badge(
          id: 'supporter_1',
          name: l10n.badgeSupport,
          description: l10n.badgeSupportDetail,
          iconPath: 'lib/assets/badges/soutien.webp',
          type: BadgeType.supporter,
          requirement: 1,
        ),
        // Vegan years badges
        Badge(
          id: 'vegan_1_year',
          name: l10n.badgeYears(1),
          description: l10n.badgeYearsDetail(1),
          iconPath: 'lib/assets/badges/1an.webp',
          type: BadgeType.veganYears,
          requirement: 1,
        ),
        Badge(
          id: 'vegan_2_years',
          name: l10n.badgeYears(2),
          description: l10n.badgeYearsDetail(2),
          iconPath: 'lib/assets/badges/2ans.webp',
          type: BadgeType.veganYears,
          requirement: 2,
        ),
        Badge(
          id: 'vegan_5_years',
          name: l10n.badgeYears(5),
          description: l10n.badgeYearsDetail(5),
          iconPath: 'lib/assets/badges/5ans.webp',
          type: BadgeType.veganYears,
          requirement: 5,
        ),
        Badge(
          id: 'vegan_10_years',
          name: l10n.badgeYears(10),
          description: l10n.badgeYearsDetail(10),
          iconPath: 'lib/assets/badges/10ans.webp',
          type: BadgeType.veganYears,
          requirement: 10,
        ),

        // Products sent badges
        Badge(
          id: 'first_product',
          name: l10n.badgeFirstProduct,
          description: l10n.badgeFirstProductDetail,
          iconPath: 'lib/assets/badges/1product.webp',
          type: BadgeType.productsSent,
          requirement: 1,
        ),
        Badge(
          id: 'products_10',
          name: l10n.badgeBeginner,
          spokenName: l10n.badgeBeginnerSpoken,
          description: l10n.badgeProductsDetail(10),
          iconPath: 'lib/assets/badges/10products.webp',
          type: BadgeType.productsSent,
          requirement: 10,
        ),
        Badge(
          id: 'products_50',
          name: l10n.badgeActive,
          spokenName: l10n.badgeActiveSpoken,
          description: l10n.badgeProductsDetail(50),
          iconPath: 'lib/assets/badges/50products.webp',
          type: BadgeType.productsSent,
          requirement: 50,
        ),
        Badge(
          id: 'products_100',
          name: l10n.badgeExpert,
          spokenName: l10n.badgeExpertSpoken,
          description: l10n.badgeProductsDetail(100),
          iconPath: 'lib/assets/badges/100products.webp',
          type: BadgeType.productsSent,
          requirement: 100,
        ),
        Badge(
          id: 'products_500',
          name: l10n.badgeLegend,
          description: l10n.badgeProductsDetail(500),
          iconPath: 'lib/assets/badges/500products.webp',
          type: BadgeType.productsSent,
          requirement: 500,
        ),

        // Error report badges
        Badge(
          id: 'error_report_1',
          name: 'Sherlock',
          description: l10n.badgeSherlockDetail,
          iconPath: 'lib/assets/badges/sherlock.webp',
          type: BadgeType.errorReport,
          requirement: 1,
        ),

        // The Parcours 321 Vegan: its rat, dressed up a little more each week
        Badge(
          id: 'veganuary_course',
          name: l10n.courseName,
          description: l10n.badgeCourseDetail,
          iconPath: 'lib/assets/images/rat/rat-1.webp',
          type: BadgeType.veganuaryCourse,
          requirement: 1,
        ),
      ];
}
