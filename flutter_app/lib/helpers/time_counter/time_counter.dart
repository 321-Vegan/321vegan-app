/// Elapsed time since a target date, split into calendar units.
class TimeBreakdown {
  final int years, months, days, hours, minutes, seconds;

  const TimeBreakdown({
    this.years = 0,
    this.months = 0,
    this.days = 0,
    this.hours = 0,
    this.minutes = 0,
    this.seconds = 0,
  });

  /// Computes the breakdown between [target] and [now]. Returns zeros when
  /// [target] is null or in the future.
  factory TimeBreakdown.between(DateTime? target, DateTime now) {
    if (target == null || !now.isAfter(target)) return const TimeBreakdown();

    int years = now.year - target.year;
    int months = now.month - target.month;
    int days = now.day - target.day;
    int hours = now.hour - target.hour;
    int minutes = now.minute - target.minute;
    int seconds = now.second - target.second;

    if (seconds < 0) {
      seconds += 60;
      minutes -= 1;
    }
    if (minutes < 0) {
      minutes += 60;
      hours -= 1;
    }
    if (hours < 0) {
      hours += 24;
      days -= 1;
    }
    if (days < 0) {
      days += DateTime(now.year, now.month, 0).day;
      months -= 1;
    }
    if (months < 0) {
      months += 12;
      years -= 1;
    }

    return TimeBreakdown(
      years: years,
      months: months,
      days: days,
      hours: hours,
      minutes: minutes,
      seconds: seconds,
    );
  }

  /// For screen readers, down to the minute and without the zeros:
  /// "2 ans, 4 mois et 1 jour".
  String get spoken {
    final parts = [
      if (years > 0) '$years ${years > 1 ? 'ans' : 'an'}',
      if (months > 0) '$months mois',
      if (days > 0) '$days ${days > 1 ? 'jours' : 'jour'}',
      if (hours > 0) '$hours ${hours > 1 ? 'heures' : 'heure'}',
      if (minutes > 0) '$minutes ${minutes > 1 ? 'minutes' : 'minute'}',
    ];
    if (parts.isEmpty) return "moins d'une minute";
    if (parts.length == 1) return parts.single;
    return '${parts.sublist(0, parts.length - 1).join(', ')} et ${parts.last}';
  }
}

