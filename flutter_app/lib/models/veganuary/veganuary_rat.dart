import 'dart:ui' show Offset, Rect;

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
/// of each next week (glasses out of a parcel, bow tie, mortarboard, then
/// the medal of the last one), and an avatar once the course is done.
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

  /// The box as it arrives, closed and still: the first day of the first
  /// week, and the parcels of the next ones (see [inParcel]).
  static String get closedBox => box(0);

  /// The box the day [index] of the first week (from 0); the last one past
  /// [boxStages] (the rat is out the last day, see [openBox]).
  static String box(int index) =>
      'lib/assets/images/rat/box-${index.clamp(0, boxStages - 1) + 1}.webp';

  /// The box once the rat is out of it, a hole in its side: the end of the
  /// first week, the rat next to it.
  static const String openBox = 'lib/assets/images/rat/box-open.webp';

  /// The hole the rat comes out of, as fractions of [openBox].
  static const Rect boxHole = Rect.fromLTRB(0.082, 0.317, 0.515, 0.716);

  /// From the second week on (an item to get), a parcel ([closedBox])
  /// arrives next to the rat each week and gets a post stamp each day,
  /// [stamps] at most. The last day, it vanishes and the item shows up in
  /// its place.
  static bool inParcel(int week) => item(week) != null;

  /// Stamps on a week's parcel, at most: a day each, but the last.
  static const int stamps = 6;

  /// The rat waiting for week [week]'s item, as the week before left it:
  /// out of its box, its lines moving, the second week.
  static String ratBefore(int week) =>
      week <= 2 ? animatedRat : image(week - 1);

  /// The sides of the box ([closedBox]) the stamps go on, by
  /// their corners (top left, top right, bottom right, bottom left) as
  /// fractions of the image: the small one in front, on the left (the
  /// rat's side)...
  static const List<Offset> boxFront = [
    Offset(0.027, 0.233),
    Offset(0.415, 0.334),
    Offset(0.417, 0.950),
    Offset(0.067, 0.706),
  ];

  /// ... and the long one, on the right, in perspective (its far end on
  /// the right).
  static const List<Offset> boxSide = [
    Offset(0.415, 0.332),
    Offset(0.957, 0.086),
    Offset(0.910, 0.557),
    Offset(0.417, 0.953),
  ];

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
