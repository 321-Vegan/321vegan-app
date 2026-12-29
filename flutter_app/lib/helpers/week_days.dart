import 'package:vegan_app/l10n/l10n.dart';

/// Name of a day of the week (0 = monday), in the app's language: "lundi",
/// "Monday". French names start with a capital only when [capitalize].
String dayName(int day, {bool capitalize = false}) {
  final name = switch (day % 7) {
    0 => l10n.dayMonday,
    1 => l10n.dayTuesday,
    2 => l10n.dayWednesday,
    3 => l10n.dayThursday,
    4 => l10n.dayFriday,
    5 => l10n.daySaturday,
    _ => l10n.daySunday,
  };
  return capitalize ? '${name[0].toUpperCase()}${name.substring(1)}' : name;
}

/// "Lun", "Mon" (0 = monday).
String shortDayName(int day) => dayName(day, capitalize: true).substring(0, 3);
