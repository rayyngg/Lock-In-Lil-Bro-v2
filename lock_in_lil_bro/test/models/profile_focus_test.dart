import 'package:flutter_test/flutter_test.dart';

import 'package:lock_in_lil_bro/models/app_user_profile.dart';
import 'package:lock_in_lil_bro/models/calendar_cosmetic.dart';
import 'package:lock_in_lil_bro/models/focus_session.dart';

void main() {
  test(
    'old profiles and retired cosmetic IDs fall back to usable defaults',
    () {
      final profile = AppUserProfile.fromMap({'id': 'u', 'username': '  '});
      expect(profile.username, 'LilBro');
      expect(profile.credits, 0);
      expect(
        CalendarCosmetic.byId('retired'),
        CalendarCosmetic.defaultCosmetic,
      );
    },
  );

  test(
    'focus history labels seconds, minutes, and hours without rolling over',
    () {
      for (final (seconds, label) in [
        (59, '59s'),
        (60, '1m 0s'),
        (3661, '1h 1m 1s'),
      ]) {
        final session = FocusSession.fromMap({
          'id': 'focus',
          'started_at': '2026-07-01T10:00:00Z',
          'duration_seconds': seconds.toString(),
        });
        expect(session.durationLabel, label);
      }
    },
  );
}
