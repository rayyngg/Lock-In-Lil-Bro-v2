import 'package:lock_in_lil_bro/models/date_labels.dart';

class Event {
  final String? id;
  final String name;
  final DateTime eventDate;
  final String profileId;
  final DateTime? createdAt;

  Event({
    this.id,
    required this.name,
    required this.eventDate,
    required this.profileId,
    this.createdAt,
  });

  Event copyWith({
    String? id,
    String? name,
    DateTime? eventDate,
    String? profileId,
    DateTime? createdAt,
  }) {
    return Event(
      id: id ?? this.id,
      name: name ?? this.name,
      eventDate: eventDate ?? this.eventDate,
      profileId: profileId ?? this.profileId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  String get dateLabel => eventDate.shortDate;
  String get timeLabel => eventDate.clockTime;

  // events.event_date stores local wall time without a time zone.
  static String databaseTimestamp(DateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    final second = date.second.toString().padLeft(2, '0');

    return '${date.isoDate} $hour:$minute:$second';
  }

  Map<String, dynamic> toInsertMap(String userId) {
    return {
      'user_id': userId,
      'profile_id': profileId,
      'name': name,
      'event_date': databaseTimestamp(eventDate),
    };
  }

  factory Event.fromMap(Map<String, dynamic> map) {
    return Event(
      id: map['id'] as String?,
      name: map['name'] as String,
      eventDate: DateTime.parse(map['event_date'] as String),
      profileId: map['profile_id'] as String,
      createdAt: map['created_at'] == null
          ? null
          : DateTime.parse(map['created_at'] as String),
    );
  }
}
