import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../l10n/l10n.dart';
import '../../services/push_notification_service.dart';
import 'app_dialog.dart';
import 'icon_snack_bar.dart';

/// After a signalement: offers the pushes in our own dialog before the OS
/// one, which iOS only shows once — a reflex refusal there is final.
/// "Plus tard" (or an OS refusal) snoozes the offer for a while, since the
/// settings switch can't silence it then (shown off already). Already
/// allowed: just registers the device.
Future<void> offerPushNotifications(BuildContext context) async {
  if (!await PushNotificationService.needsPermission()) {
    await PushNotificationService.registerDevice();
    return;
  }
  if (await PushNotificationService.isOfferSnoozed() || !context.mounted) {
    return;
  }
  final accepted = await showDialog<bool>(
    context: context,
    builder: (ctx) => AppDialog(
      image: 'lib/assets/images/characters/cow-ok.webp',
      title: ctx.l10n.pushOfferTitle,
      message: ctx.l10n.pushOfferMessage,
      primaryLabel: ctx.l10n.commonYes,
      onPrimary: () => Navigator.of(ctx).pop(true),
      secondaryLabel: ctx.l10n.commonLater,
      onSecondary: () => Navigator.of(ctx).pop(false),
    ),
  );
  if (accepted != true) {
    await PushNotificationService.snoozeOffer();
    return;
  }
  if (await PushNotificationService.registerDevice(prompt: true)) return;
  await PushNotificationService.snoozeOffer();
  if (context.mounted) showPushBlockedSnackBar(context);
}

/// The OS permission is refused: only the phone settings can give it back
/// (the OS no longer shows its prompt).
void showPushBlockedSnackBar(BuildContext context) {
  // Not looked up on tap: [context] may be gone by then (closed sheet)
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(iconSnackBar(
      icon: Icons.notifications_off_outlined,
      message: context.l10n.pushBlocked,
      color: Colors.grey.shade800,
      actionLabel: context.l10n.pushBlockedButton,
      onAction: () {
        messenger.hideCurrentSnackBar();
        openAppSettings();
      },
    ));
}
