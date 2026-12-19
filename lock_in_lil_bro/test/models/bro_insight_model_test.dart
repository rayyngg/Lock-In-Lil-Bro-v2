import 'package:flutter_test/flutter_test.dart';
import 'package:lock_in_lil_bro/models/bro_insight.dart';

void main() {
  group('BroInsight', () {
    test('parses a valid Bro Insight response from Edge Function', () {
      final map = {
        'cached': true,
        'generated_at': '2026-07-21T10:00:00Z',
        'period_start': '2026-07-14T10:00:00Z',
        'period_end': '2026-07-21T10:00:00Z',
        'metrics': {
          'focus': {
            'total_sessions': 3,
            'total_focus_minutes': 90,
          },
          'tasks': {
            'completed_task_count': 5,
            'late_task_count': 1,
          },
        },
        'insight': {
          'headline': 'Strong week, lil bro',
          'summary': 'You completed several tasks and used focus sessions.',
          'wins': ['Completed 5 tasks', 'Used focus mode'],
          'improvement_areas': ['Reduce late completions'],
          'focus_session_analysis': 'Your focus sessions were consistent.',
          'task_completion_analysis': 'Most tasks were completed on time.',
          'recommendations': ['Start earlier', 'Use shorter focus blocks'],
          'next_week_goal': 'Complete 3 tasks before the deadline.',
          'big_bro_message': 'Keep locking in.',
        },
      };

      final insight = BroInsight.fromMap(map);

      expect(insight.cached, isTrue);
      expect(insight.headline, 'Strong week, lil bro');
      expect(insight.summary, contains('completed'));
      expect(insight.wins.length, 2);
      expect(insight.improvementAreas.length, 1);
      expect(insight.recommendations.length, 2);
      expect(insight.metrics['focus'], isA<Map>());
      expect(insight.generatedAt, isNotNull);
      expect(insight.periodStart, isNotNull);
      expect(insight.periodEnd, isNotNull);
    });

    test('handles missing insight fields safely', () {
      final map = {
        'cached': false,
        'metrics': {},
        'insight': {},
      };

      final insight = BroInsight.fromMap(map);

      expect(insight.cached, isFalse);
      expect(insight.headline, 'Bro’s Insight');
      expect(insight.summary, '');
      expect(insight.wins, isEmpty);
      expect(insight.improvementAreas, isEmpty);
      expect(insight.recommendations, isEmpty);
    });
  });
}
