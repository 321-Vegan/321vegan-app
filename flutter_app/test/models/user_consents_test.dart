import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vegan_app/models/auth.dart';
import 'package:vegan_app/models/user.dart';
import 'package:vegan_app/widgets/auth/terms_sheet.dart';

void main() {
  group('User consents', () {
    test('read from the profile', () {
      final user = User.fromJson({
        'terms_up_to_date': false,
        'current_terms_version': '2026-12-15',
        'marketing_emails': true,
      });
      expect(user.termsUpToDate, isFalse);
      expect(user.currentTermsVersion, '2026-12-15');
      expect(user.marketingEmails, isTrue);
    });

    test('an API that does not keep consents asks for nothing', () {
      final user = User.fromJson({'id': 1, 'email': 'a@b.fr'});
      expect(user.termsUpToDate, isTrue);
      expect(user.currentTermsVersion, isNull);
      expect(user.marketingEmails, isFalse);
    });
  });

  group('Terms sheet at launch', () {
    User user(int id, String version, {bool upToDate = false}) =>
        User.fromJson({
          'id': id,
          'terms_up_to_date': upToDate,
          'current_terms_version': version,
        });

    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('once per version of the terms', () async {
      expect(await TermsGate.dueAtLaunch(user(1, '2026-12-15')), isTrue);
      expect(await TermsGate.dueAtLaunch(user(1, '2026-12-15')), isFalse);
      // New terms: shown again
      expect(await TermsGate.dueAtLaunch(user(1, '2027-06-01')), isTrue);
    });

    test('for another account on the same phone', () async {
      expect(await TermsGate.dueAtLaunch(user(1, '2026-12-15')), isTrue);
      expect(await TermsGate.dueAtLaunch(user(2, '2026-12-15')), isTrue);
    });

    test('never when the terms are accepted', () async {
      final accepted = user(1, '2026-12-15', upToDate: true);
      expect(await TermsGate.dueAtLaunch(accepted), isFalse);
    });
  });

  test('the registration sends the consents', () {
    final json = RegisterRequest(
      email: 'a@b.fr',
      password: 'x',
      nickname: 'Camille',
      acceptTerms: true,
    ).toJson();
    expect(json['accept_terms'], isTrue);
    expect(json['marketing_emails'], isFalse);
  });
}
