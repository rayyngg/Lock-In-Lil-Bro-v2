class FocusSession {
  final String id;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int durationSeconds;
  final int broCoinsAwarded;
  final int disruptionCount;

  FocusSession({
    required this.id,
    required this.startedAt,
    this.endedAt,
    required this.durationSeconds,
    this.broCoinsAwarded = 0,
    this.disruptionCount = 0,
  });

  String get durationLabel {
    final duration = Duration(seconds: durationSeconds);

    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours}h ${minutes}m ${seconds}s';
    }

    if (minutes > 0) {
      return '${minutes}m ${seconds}s';
    }

    return '${seconds}s';
  }

  factory FocusSession.fromMap(Map<String, dynamic> map) {
    final id = map['id'];
    final startedAt = map['started_at'];
    final endedAt = map['ended_at'];
    final durationSeconds = map['duration_seconds'];

    if (id == null) {
      throw Exception('Focus session id is null. Supabase row: $map');
    }

    if (startedAt == null) {
      throw Exception('Focus session started_at is null. Supabase row: $map');
    }

    return FocusSession(
      id: id.toString(),
      startedAt: DateTime.parse(startedAt.toString()).toLocal(),
      endedAt: endedAt == null
          ? null
          : DateTime.parse(endedAt.toString()).toLocal(),
      durationSeconds: durationSeconds == null
          ? 0
          : int.parse(durationSeconds.toString()),
      disruptionCount: map['disruption_count'] as int? ?? 0,
      broCoinsAwarded: map['bro_coins_awarded'] == null
          ? 0
          : int.parse(map['bro_coins_awarded'].toString()),
    );
  }
}
