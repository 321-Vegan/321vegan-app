import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/models/badge.dart';
import 'package:vegan_app/models/veganuary/veganuary_content.dart';
import 'package:vegan_app/models/veganuary/veganuary_progress.dart';
import 'package:vegan_app/models/veganuary/veganuary_rat.dart';

void main() {
  group('VeganuaryRat', () {
    test('a rat per week, then its item; none the first week', () {
      expect(VeganuaryRat.item(1), isNull);
      for (var week = 1; week <= VeganuaryRat.stages; week++) {
        expect(File(VeganuaryRat.image(week)).existsSync(), isTrue);
        final item = VeganuaryRat.item(week);
        if (item != null) expect(File(item.image).existsSync(), isTrue);
      }
      expect(File('lib/assets/avatars/${VeganuaryRat.avatar}').existsSync(),
          isTrue);
    });

    test('stays the last one past the last week, the first before any', () {
      expect(VeganuaryRat.image(9), VeganuaryRat.image(VeganuaryRat.stages));
      expect(VeganuaryRat.image(0), VeganuaryRat.image(1));
    });

    test('the first week: a box per day, then open, the rat next to it', () {
      final boxes = {
        for (var day = 0; day < VeganuaryRat.boxStages; day++)
          VeganuaryRat.box(day),
      };
      expect(boxes, hasLength(VeganuaryRat.boxStages));
      for (final image in [
        ...boxes,
        VeganuaryRat.openBox,
        VeganuaryRat.animatedRat,
      ]) {
        expect(File(image).existsSync(), isTrue, reason: image);
      }
      // A longer week: the last box
      expect(VeganuaryRat.box(9), VeganuaryRat.box(VeganuaryRat.boxStages - 1));
    });

    test('from the second week: a parcel, stamped on its sides', () {
      expect(VeganuaryRat.inParcel(1), isFalse);
      for (var week = 2; week <= VeganuaryRat.stages; week++) {
        expect(VeganuaryRat.inParcel(week), isTrue);
      }
      expect(File(VeganuaryRat.closedBox).existsSync(), isTrue);
      for (final face in [VeganuaryRat.boxFront, VeganuaryRat.boxSide]) {
        expect(face, hasLength(4));
        for (final corner in face) {
          expect(corner.dx, inInclusiveRange(0, 1));
          expect(corner.dy, inInclusiveRange(0, 1));
        }
      }
    });

    test('the rat waiting for its item: as the week before left it', () {
      expect(VeganuaryRat.ratBefore(2), VeganuaryRat.animatedRat);
      expect(VeganuaryRat.ratBefore(3), VeganuaryRat.image(2));
      expect(VeganuaryRat.ratBefore(5), VeganuaryRat.image(4));
    });
  });

  test('weeks done: only the ones with every day done', () {
    VeganuaryWeek week(int number, List<int> days) => VeganuaryWeek(
          number: number,
          title: 'Semaine $number',
          myths: const [],
          days: [
            for (final day in days)
              VeganuaryDay(
                  number: day, icon: VeganuaryDayIcon.info, steps: const []),
          ],
        );
    final weeks = [
      week(1, [1, 2]),
      week(2, [3, 4]),
    ];
    var progress = const VeganuaryProgress();
    for (final day in [1, 2, 3]) {
      progress = progress.withCompleted(day, now: DateTime(2026, 2, day));
    }
    expect(progress.weeksDone(weeks), 1);
  });

  group('The course\'s badge, a single one that evolves', () {
    final badge =
        Badges.all.singleWhere((b) => b.type == BadgeType.veganuaryCourse);

    bool unlocked(int weeks) => badge.isUnlocked(
          productsSent: 0,
          veganSince: null,
          supporterLevel: 0,
          errorSolved: 0,
          courseWeeks: weeks,
        );

    test('unlocked once the first week is done', () {
      expect(unlocked(0), isFalse);
      expect(unlocked(1), isTrue);
    });

    test('its image is the rat of the weeks done', () {
      expect(badge.icon(courseWeeks: 0), VeganuaryRat.image(1));
      expect(badge.icon(courseWeeks: 3), VeganuaryRat.image(3));
      expect(badge.icon(courseWeeks: 5), VeganuaryRat.image(5));
    });

    test('the other badges keep their image', () {
      final other =
          Badges.all.firstWhere((b) => b.type != BadgeType.veganuaryCourse);
      expect(other.icon(courseWeeks: 3), other.iconPath);
    });
  });
}
