import 'package:flutter/material.dart';
import '../../services/analytics_service.dart';
import 'settings_toggle_tile.dart';

/// The anonymous usage statistics on or off (on by default, CNIL audience
/// measurement exemption: an opt-out, no consent asked), in the settings.
class AnalyticsToggle extends StatelessWidget {
  const AnalyticsToggle({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AnalyticsService.enabled,
      builder: (context, enabled, _) => SettingsToggleTile(
        title: "Statistiques d'usage",
        subtitle: 'Anonymes, jamais liées à votre compte',
        value: enabled,
        onChanged: AnalyticsService.setEnabled,
      ),
    );
  }
}
