import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import '../../models/b12_reminder_settings.dart';
import '../../services/b12_reminder_service.dart';
import '../../services/notification_service.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';
import '../../themes/app_spacing.dart';
import '../../themes/app_text_styles.dart';
import '../shared/animated_reveal.dart';
import '../shared/app_button.dart';
import '../shared/bottom_sheet_shell.dart';
import '../shared/form_error_banner.dart';
import '../shared/info_box.dart';
import '../shared/push_permission_prompt.dart';
import '../shared/tap_area.dart';

const List<String> _dayLabels = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];

/// [_dayLabels] in full, for screen readers.
const List<String> _spokenDayLabels = [
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];

/// Bottom sheet for editing B12 reminder settings — frequency, day(s) of
/// week or day of month, and time. Opened from Settings and the Dashboard's B12 banner.
class B12ReminderSettingsModal extends StatefulWidget {
  const B12ReminderSettingsModal({super.key});

  @override
  State<B12ReminderSettingsModal> createState() =>
      _B12ReminderSettingsModalState();
}

class _B12ReminderSettingsModalState extends State<B12ReminderSettingsModal> {
  B12ReminderSettings _settings = B12ReminderSettings();

  /// As loaded, to tell when [_settings] is edited ([_scheduleEdited]).
  B12ReminderSettings _savedSettings = B12ReminderSettings();
  bool _isLoading = true;
  bool _isSaving = false;
  DateTime? _nextNotification;

  /// Set by a Save with a choice missing: says which, until it's chosen.
  bool _showMissingChoice = false;
  String? _saveError;

  /// In the sheet, not in a SnackBar: it would show behind the sheet.
  String? get _errorMessage =>
      (_showMissingChoice ? _missingChoice(_settings) : null) ?? _saveError;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final settings = await B12ReminderService.getSettings();
    final nextTime = await B12ReminderService.getNextNotificationTime();

    if (mounted) {
      setState(() {
        _settings = settings;
        _savedSettings = settings;
        _nextNotification = nextTime;
        _isLoading = false;
      });
    }
  }

  /// Whether the schedule differs from the saved one: the "Prochaine
  /// prise" box, computed from the saved one, is hidden until it's saved
  /// (or edited back).
  bool get _scheduleEdited {
    final edited = _settings;
    final saved = _savedSettings;
    if (edited.frequency != saved.frequency ||
        edited.hour != saved.hour ||
        edited.minute != saved.minute) {
      return true;
    }
    switch (edited.frequency) {
      case ReminderFrequency.daily:
        return false;
      case ReminderFrequency.weekly:
      case ReminderFrequency.biweekly:
        return edited.dayOfWeek != saved.dayOfWeek;
      case ReminderFrequency.twiceWeekly:
        return !setEquals(
            edited.daysOfWeek?.toSet(), saved.daysOfWeek?.toSet());
      case ReminderFrequency.monthly:
        return edited.dayOfMonth != saved.dayOfMonth;
    }
  }

  /// What's missing for the chosen frequency, null when it can be saved.
  String? _missingChoice(B12ReminderSettings settings) {
    switch (settings.frequency) {
      case ReminderFrequency.daily:
        return null;
      case ReminderFrequency.twiceWeekly:
        return settings.daysOfWeek?.length == 2
            ? null
            : 'Choisissez 2 jours de la semaine.';
      case ReminderFrequency.weekly:
      case ReminderFrequency.biweekly:
        return settings.dayOfWeek == null
            ? 'Choisissez un jour de la semaine.'
            : null;
      case ReminderFrequency.monthly:
        return settings.dayOfMonth == null
            ? 'Choisissez un jour du mois.'
            : null;
    }
  }

  Future<void> _saveSettings() async {
    // Reaching Save (there's no separate on/off switch on this sheet
    // anymore) means the user wants reminders on with these settings.
    // No start date: saving restarts the biweekly cycle from the last
    // dose (B12ReminderService sets it).
    final settings = _settings.copyWith(enabled: true, biweeklyStartDate: null);

    if (_missingChoice(settings) != null) {
      setState(() => _showMissingChoice = true);
      return;
    }

    setState(() {
      _isSaving = true;
      _saveError = null;
    });
    try {
      final allowed = await B12ReminderService.scheduleReminder(settings);
      if (allowed) await NotificationService().showTestNotification();

      // Closing the sheet, after which the "Rappels" switch shows on, is
      // the confirmation — no snackbar needed. Notifications refused: the
      // reminder is on but can't show, said once the sheet is closed (a
      // SnackBar shows behind an open sheet).
      if (!mounted) return;
      Navigator.pop(context);
      if (!allowed) showPushBlockedSnackBar(context);
    } catch (e) {
      debugPrint('B12 reminder not saved: $e');
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveError = "Le rappel n'a pas pu être enregistré. Réessayez.";
      });
    }
  }

  Future<void> _disableReminders() async {
    setState(() => _isSaving = true);
    final settings = _settings.copyWith(enabled: false);
    await B12ReminderService.scheduleReminder(settings);
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return BottomSheetShell(
      child: _isLoading
          ? SizedBox(
              height: 400.h,
              child: const Center(child: CircularProgressIndicator()),
            )
          : ConstrainedBox(
              constraints:
                  BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      container: true,
                      header: true,
                      child: Text('Rappel de votre B12',
                          style: AppTextStyles.baloo26),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      'N\'oubliez plus jamais de prendre votre B12 !',
                      style: TextStyle(
                        fontSize: 42.sp,
                        color: Colors.grey[600],
                        height: 1.3,
                      ),
                    ),
                    SizedBox(height: AppSpacing.section),
                    _sectionLabel('Fréquence'),
                    SizedBox(height: AppSpacing.afterTitle),
                    _buildFrequencyOption('Tous les jours', ReminderFrequency.daily),
                    SizedBox(height: AppSpacing.item),
                    _buildFrequencyOption('Une fois par semaine', ReminderFrequency.weekly),
                    SizedBox(height: AppSpacing.item),
                    _buildFrequencyOption(
                        'Deux fois par semaine', ReminderFrequency.twiceWeekly),
                    SizedBox(height: AppSpacing.item),
                    _buildFrequencyOption(
                        'Toutes les deux semaines', ReminderFrequency.biweekly),
                    SizedBox(height: AppSpacing.item),
                    _buildFrequencyOption(
                        'Une fois par mois', ReminderFrequency.monthly),
                    if (_settings.frequency == ReminderFrequency.monthly) ...[
                      SizedBox(height: AppSpacing.section),
                      _sectionLabel('Jour du mois'),
                      SizedBox(height: AppSpacing.afterTitle),
                      _buildMonthDayGrid(),
                    ] else if (_settings.frequency == ReminderFrequency.twiceWeekly) ...[
                      SizedBox(height: AppSpacing.section),
                      _sectionLabel('Jours de la semaine (2 jours)'),
                      SizedBox(height: AppSpacing.afterTitle),
                      _buildDayRow(
                        isSelected: (day) => (_settings.daysOfWeek ?? []).contains(day),
                        onTap: (day) => setState(() {
                          final days = List<int>.from(_settings.daysOfWeek ?? []);
                          if (days.contains(day)) {
                            days.remove(day);
                          } else if (days.length < 2) {
                            days.add(day);
                          } else {
                            days.removeAt(0);
                            days.add(day);
                          }
                          _settings = _settings.copyWith(daysOfWeek: days);
                        }),
                      ),
                    ] else if (_settings.frequency != ReminderFrequency.daily) ...[
                      SizedBox(height: AppSpacing.section),
                      _sectionLabel('Jour de la semaine'),
                      SizedBox(height: AppSpacing.afterTitle),
                      _buildDayRow(
                        isSelected: (day) => _settings.dayOfWeek == day,
                        onTap: (day) => setState(() {
                          _settings = _settings.copyWith(dayOfWeek: day);
                        }),
                      ),
                    ],
                    SizedBox(height: AppSpacing.section),
                    _sectionLabel('Heure'),
                    _buildTimeWheel(),
                    AnimatedReveal(
                      visible: _nextNotification != null && !_scheduleEdited,
                      child: _nextNotification == null
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: EdgeInsets.only(top: AppSpacing.item),
                              child: InfoBox(
                                iconAsset:
                                    'lib/assets/images/icons/info-circle.webp',
                                text: 'Prochaine prise : '
                                    '${_capitalizeFr(B12ReminderService.relativeDayLabel(_nextNotification!))} '
                                    'à ${DateFormat('HH:mm').format(_nextNotification!)}.',
                              ),
                            ),
                    ),
                    if (_errorMessage != null) ...[
                      SizedBox(height: AppSpacing.item),
                      FormErrorBanner(message: _errorMessage!),
                    ],
                    SizedBox(height: AppSpacing.section),
                    SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        label: _settings.enabled ? 'Enregistrer' : 'Activer les rappels',
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        isLoading: _isSaving,
                        onPressed: _saveSettings,
                      ),
                    ),
                    if (_settings.enabled) ...[
                      SizedBox(height: 8.h),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton(
                          onPressed: _isSaving ? null : _disableReminders,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.grey[600],
                            padding: EdgeInsets.symmetric(vertical: 20.h),
                          ),
                          child: Text(
                            'Désactiver les rappels',
                            style: TextStyle(fontSize: 38.sp, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  String _capitalizeFr(String text) =>
      text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

  Widget _sectionLabel(String label) {
    return Semantics(
      container: true,
      header: true,
      child: Text(label, style: AppTextStyles.baloo22),
    );
  }

  Widget _buildFrequencyOption(String label, ReminderFrequency frequency) {
    final isSelected = _settings.frequency == frequency;

    return Material(
      color: Colors.transparent,
      child: TapArea.ink(
        selected: isSelected,
        onTap: () {
          setState(() {
            if (frequency == ReminderFrequency.twiceWeekly) {
              _settings = _settings.copyWith(
                frequency: frequency,
                daysOfWeek: _settings.daysOfWeek ?? [1, 4],
              );
            } else if (frequency == ReminderFrequency.monthly) {
              _settings = _settings.copyWith(
                frequency: frequency,
                dayOfMonth: _settings.dayOfMonth ??
                    DateTime.now()
                        .day
                        .clamp(1, B12ReminderSettings.maxDayOfMonth),
              );
            } else {
              _settings = _settings.copyWith(
                frequency: frequency,
                dayOfWeek: frequency != ReminderFrequency.daily
                    ? (_settings.dayOfWeek ?? 1)
                    : null,
              );
            }
          });
        },
        customBorder: squircleBorder(radius: 36.r),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 48.w, vertical: 60.h),
          decoration: ShapeDecoration(
            color: isSelected ? kSecondaryTag : Colors.white,
            shape: squircleBorder(
              radius: 36.r,
              side: BorderSide(
                color: isSelected ? kAccentYellow : kBorderDefault,
                width: isSelected ? 2 : 1,
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppTextStyles.bodyRegular15.copyWith(
                    fontWeight: const FontWeight(400),
                    color: isSelected ? kAccentYellow : null,
                  ),
                ),
              ),
              SizedBox(
                width: 76.w,
                height: 76.w,
                child: isSelected
                    ? Center(
                        child: Image.asset(
                          'lib/assets/images/icons/solid-check.webp',
                          width: 60.w,
                          height: 60.w,
                          color: kAccentYellow,
                          colorBlendMode: BlendMode.srcIn,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Seven equal-width day pills in a single row (Lun…Dim) so they always
  /// fit the sheet's width instead of wrapping unevenly.
  Widget _buildDayRow({
    required bool Function(int day) isSelected,
    required void Function(int day) onTap,
  }) {
    return Row(
      children: List.generate(7, (i) {
        final day = i + 1;
        return Expanded(
          child: _buildDayPill(
            label: _dayLabels[i],
            spokenLabel: _spokenDayLabels[i],
            selected: isSelected(day),
            onTap: () => onTap(day),
          ),
        );
      }),
    );
  }

  /// Days 1-[B12ReminderSettings.maxDayOfMonth] as rows of seven pills,
  /// same look as [_buildDayRow].
  Widget _buildMonthDayGrid() {
    const perRow = 7;
    const rows = B12ReminderSettings.maxDayOfMonth ~/ perRow;
    return Column(
      children: List.generate(rows, (row) {
        return Padding(
          padding: EdgeInsets.only(top: row == 0 ? 0 : 12.h),
          child: Row(
            children: List.generate(perRow, (col) {
              final day = row * perRow + col + 1;
              return Expanded(
                child: _buildDayPill(
                  label: '$day',
                  spokenLabel: 'Le $day du mois',
                  selected: _settings.dayOfMonth == day,
                  onTap: () => setState(() {
                    _settings = _settings.copyWith(dayOfMonth: day);
                  }),
                ),
              );
            }),
          ),
        );
      }),
    );
  }

  Widget _buildDayPill({
    required String label,
    required String spokenLabel,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: TapArea(
        label: spokenLabel,
        selected: selected,
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 18.h),
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: selected ? kAccentYellow : Colors.white,
            shape: squircleBorder(
              radius: 16.r,
              side: BorderSide(color: selected ? kAccentYellow : kBorderDefault),
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.bodyMedium15.copyWith(
              fontWeight: const FontWeight(400),
              color: selected ? Colors.white : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTimeWheel() {
    final initial = DateTime(2024, 1, 1, _settings.hour, _settings.minute);
    return SizedBox(
      height: 280.h,
      child: CupertinoTheme(
        data: CupertinoTheme.of(context).copyWith(
          textTheme: CupertinoTheme.of(context).textTheme.copyWith(
                dateTimePickerTextStyle: CupertinoTheme.of(context)
                    .textTheme
                    .dateTimePickerTextStyle
                    .copyWith(fontFamily: 'Baloo2'),
              ),
        ),
        child: CupertinoDatePicker(
          mode: CupertinoDatePickerMode.time,
          use24hFormat: true,
          initialDateTime: initial,
          onDateTimeChanged: (date) => setState(() {
            _settings = _settings.copyWith(hour: date.hour, minute: date.minute);
          }),
        ),
      ),
    );
  }

}
