import 'package:flutter_test/flutter_test.dart';

import 'package:lock_in_lil_bro/models/event.dart';

void main() {
  group('Event model', () {
    test('parses event from Supabase map', () {
      final event = Event.fromMap({
        'id': 'event-1',
        'profile_id': 'user-1',
        'user_id': 'user-1',
        'name': 'Orbital submission',
        'event_date': '2026-07-27T09:00:00Z',
        'created_at': '2026-07-21T09:00:00Z',
      });

      expect(event.name, 'Orbital submission');
      expect(event.eventDate, DateTime.utc(2026, 7, 27, 9));
      expect(event.createdAt, DateTime.utc(2026, 7, 21, 9));
      expect(event.profileId, 'user-1');
    });
  });
}
