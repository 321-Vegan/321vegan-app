import 'dart:ui' show Rect;

/// An item the rat gets at the end of a week: its image, as big as the
/// rat's (laid over it, it's in place), and where it is in it.
class VeganuaryRatItem {
  final String image;

  /// Its bounds, as fractions of the rat's image.
  final Rect bounds;

  const VeganuaryRatItem(this.image, this.bounds);
}

/// The course's badge, a single one that evolves: a rat, coming out of a
/// box at the end of the first week, dressed up a little more at the end
/// of each next week (glasses, bow tie, mortarboard, then the medal of the
/// last one), and an avatar once the course is done.
abstract final class VeganuaryRat {
  static const int stages = 5;

  /// Width / height of its images.
  static const double aspectRatio = 1169 / 1172;

  /// In lib/assets/avatars, unlocked once the course is done: the rat as
  /// it is the first week, without its outfit.
  static const String avatar = 'rat.webp';

  static int _stage(int weeksDone) => weeksDone.clamp(1, stages);

  /// The rat once [weeksDone] weeks are done (the first one's before).
  static String image(int weeksDone) =>
      'lib/assets/images/rat/rat-${_stage(weeksDone)}.webp';

  /// The first week's rat, its lines moving (animated WebP): out of its
  /// box at the end of the week.
  static const String animatedRat = 'lib/assets/images/rat/rat-1-animated.webp';

  /// The days of the first week before the rat is out: a box arriving the
  /// first day, then something stirring inside a little more each day (an
  /// eye, a heart, a nose...). Animated WebPs (their lines move).
  static const int boxStages = 6;

  /// The box the day [index] of the first week (from 0); the last one past
  /// [boxStages] (the rat is out the last day, see [openBox]).
  static String box(int index) =>
      'lib/assets/images/rat/box-${index.clamp(0, boxStages - 1) + 1}.webp';

  /// The box once the rat is out of it, a hole in its side: the end of the
  /// first week, the rat next to it.
  static const String openBox = 'lib/assets/images/rat/box-open.webp';

  /// The hole the rat comes out of, as fractions of [openBox].
  static const Rect boxHole = Rect.fromLTRB(0.082, 0.317, 0.515, 0.716);

  /// What the week [week] adds; none the first one (the rat itself).
  static VeganuaryRatItem? item(int week) => switch (_stage(week)) {
        2 => const VeganuaryRatItem('lib/assets/images/rat/item-glasses.webp',
            Rect.fromLTRB(0.130, 0.233, 0.493, 0.410)),
        3 => const VeganuaryRatItem('lib/assets/images/rat/item-bow.webp',
            Rect.fromLTRB(0.199, 0.467, 0.489, 0.612)),
        4 => const VeganuaryRatItem('lib/assets/images/rat/item-cap.webp',
            Rect.fromLTRB(0.251, 0.061, 0.578, 0.223)),
        5 => const VeganuaryRatItem('lib/assets/images/rat/item-medal.webp',
            Rect.fromLTRB(0.499, 0.493, 0.628, 0.718)),
        _ => null,
      };
}
