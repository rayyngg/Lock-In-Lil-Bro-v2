import 'package:flutter_test/flutter_test.dart';

int minutesAfterDeadline({
  required DateTime dueDate,
  required DateTime completedAt,
}) {
  return completedAt.difference(dueDate).inMinutes;
}

bool completedEarlyOrOnTime({
  required DateTime dueDate,
  required DateTime completedAt,
}) {
  return !completedAt.isAfter(dueDate);
}

double averageSessionMinutes(List<int> durationSeconds) {
  if (durationSeconds.isEmpty) {
    return 0;
  }

  final totalSeconds = durationSeconds.reduce((a, b) => a + b);
  return totalSeconds / 60 / durationSeconds.length;
}

void main() {
  group('Productivity metrics', () {
    test('detects task completed before deadline', () {
      final dueDate = DateTime.utc(2026, 7, 27, 12);
      final completedAt = DateTime.utc(2026, 7, 27, 10);

      expect(
        completedEarlyOrOnTime(
          dueDate: dueDate,
          completedAt: completedAt,
        ),
        isTrue,
      );

      expect(
        minutesAfterDeadline(
          dueDate: dueDate,
          completedAt: completedAt,
        ),
        -120,
      );
    });

    test('detects task completed late', () {
      final dueDate = DateTime.utc(2026, 7, 27, 12);
      final completedAt = DateTime.utc(2026, 7, 27, 13, 30);

      expect(
        completedEarlyOrOnTime(
          dueDate: dueDate,
          completedAt: completedAt,
        ),
        isFalse,
      );

      expect(
        minutesAfterDeadline(
          dueDate: dueDate,
          completedAt: completedAt,
        ),
        90,
      );
    });

    test('calculates average focus session duration', () {
      final average = averageSessionMinutes([
        1800,
        3600,
        900,
      ]);

      expect(average, 35);
    });

    test('handles empty focus sessions safely', () {
      expect(averageSessionMinutes([]), 0);
    });
  });
}
