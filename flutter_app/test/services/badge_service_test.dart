import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/services/badge_service.dart';

void main() {
  test("the course's badge: never in the other badges' sheet", () {
    // Its own sheet at the end of its week, not on the next product sent
    expect(
      BadgeService.toShow(['first_product', 'veganuary_course'])
          .map((badge) => badge.id),
      ['first_product'],
    );
    expect(BadgeService.toShow(['veganuary_course']), isEmpty);
  });
}
