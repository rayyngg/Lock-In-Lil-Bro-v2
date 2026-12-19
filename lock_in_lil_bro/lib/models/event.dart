class Event {
  final String? id;
  final String name;
  final DateTime eventDate;
  final String profileId;
  final DateTime? createdAt;

  Event({this.id, required this.name, required this.eventDate, required this.profileId, this.createdAt});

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

  String get dateLabel {
    return '${eventDate.month}/${eventDate.day}/${eventDate.year}';
  }

  String get timeLabel {
    final hour = eventDate.hour == 0
        ? 12
        : eventDate.hour > 12
        ? eventDate.hour - 12
        : eventDate.hour;
    final minute = eventDate.minute.toString().padLeft(2, '0');
    final period = eventDate.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  static String _dateTime(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    final second = date.second.toString().padLeft(2, '0');

    return '$year-$month-$day $hour:$minute:$second';
  }

  Map<String, dynamic> toInsertMap(String userId) {
    return {
      'user_id': userId,
      'profile_id': profileId,
      'name': name,
      'event_date': _dateTime(eventDate),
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
