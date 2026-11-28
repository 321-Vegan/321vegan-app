import 'package:flutter/material.dart';
import '../../services/veganuary_reminder_service.dart';
import '../settings/settings_toggle_tile.dart';
import '../shared/push_permission_prompt.dart';

/// The course's morning reminder on or off (on by default), in the app's
/// settings.
class VeganuaryReminderToggle extends StatefulWidget {
  const VeganuaryReminderToggle({super.key});

  @override
  State<VeganuaryReminderToggle> createState() =>
      _VeganuaryReminderToggleState();
}

class _VeganuaryReminderToggleState extends State<VeganuaryReminderToggle> {
  bool _enabled = true;

  @override
  void initState() {
    super.initState();
    VeganuaryReminderService.isEnabled().then((enabled) {
      if (mounted) setState(() => _enabled = enabled);
    });
  }

  Future<void> _toggle(bool value) async {
    setState(() => _enabled = value);
    if (!value) {
      await VeganuaryReminderService.disable();
      return;
    }
    final granted = await VeganuaryReminderService.enable();
    if (granted || !mounted) return;
    setState(() => _enabled = false);
    showPushBlockedSnackBar(context);
  }

  @override
  Widget build(BuildContext context) {
    return SettingsToggleTile(
      title: 'Rappel chaque matin à 8h',
      subtitle: 'Sauf les jours où vous avez déjà commencé',
      value: _enabled,
      onChanged: _toggle,
    );
  }
}
