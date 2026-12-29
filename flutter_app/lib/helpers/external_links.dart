import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vegan_app/l10n/l10n.dart';

/// Opens [url] outside the app (browser, phone, mail...), with a
/// message in a snack bar ([errorText]) when nothing can open it.
Future<void> openExternalUrl(
  BuildContext context,
  Uri url, {
  String? errorText,
}) async {
  final launched = await launchUrl(url, mode: LaunchMode.externalApplication);
  if (!launched && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(errorText ?? l10n.linkFailed, style: TextStyle(fontSize: 44.sp))),
    );
  }
}

/// Google Maps directions to a point.
Future<void> openItinerary(
        BuildContext context, double latitude, double longitude) =>
    openExternalUrl(
      context,
      Uri.parse('https://www.google.com/maps/dir/?api=1'
          '&destination=$latitude,$longitude'),
      errorText: l10n.directionsFailed,
    );
