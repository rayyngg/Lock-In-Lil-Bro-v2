import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lock_in_lil_bro/models/event.dart';

class EventRepository {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<Event>> fetchEvents() async {
    final user = _client.auth.currentUser;

    if (user == null) {
      return [];
    }

    final rows = await _client
        .from('events')
        .select()
        .eq('user_id', user.id)
        .order('event_date', ascending: true);

    return rows
        .map<Event>((row) => Event.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<Event> addEvent(Event event) async {
    final userId = _client.auth.currentUser!.id;

    final row = await _client
        .from('events')
        .insert(event.toInsertMap(userId))
        .select()
        .single();

    return Event.fromMap(
      Map<String, dynamic>.from(row),
    );
  }

  Future<Event> updateEventDetails({
    required String eventId,
    required String name,
    required DateTime eventDate,
  }) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to update events.');
    }

    final row = await _client
        .from('events')
        .update({
          'name': name,
          'event_date': eventDate.toUtc().toIso8601String(),
        })
        .eq('id', eventId)
        .eq('user_id', user.id)
        .select()
        .single();

    return Event.fromMap(Map<String, dynamic>.from(row));
  }

  Future<void> deleteEvent(String eventId) async {
    await _client.from('events').delete().eq('id', eventId);
  }
}
