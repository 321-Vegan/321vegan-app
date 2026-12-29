import 'package:flutter/material.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../../models/review_status.dart';
import '../../themes/app_colors.dart';
import '../shared/tag_chip.dart';

/// Moderation status of the current user's own review or rating. Labels
/// stay neutral since they apply to both "avis" and "note".
class RatingStatusChip extends StatelessWidget {
  final ReviewStatus status;

  const RatingStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      ReviewStatus.approved => TagChip(
          label: context.l10n.reviewApproved,
          color: kSemanticSuccess,
          backgroundColor: kPrimaryTag,
        ),
      ReviewStatus.pending => TagChip(
          label: context.l10n.contribPending,
          color: kAccentYellow,
          backgroundColor: kSecondaryTag,
        ),
      ReviewStatus.rejected => TagChip(
          label: context.l10n.contribRejected,
          color: kSemanticError,
        ),
    };
  }
}
