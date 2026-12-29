import 'package:flutter/material.dart';
import '../../l10n/l10n.dart';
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
        title: context.l10n.settingsAnalytics,
        subtitle: context.l10n.settingsAnalyticsDetail,
        value: enabled,
        onChanged: AnalyticsService.setEnabled,
      ),
    );
  }
}
