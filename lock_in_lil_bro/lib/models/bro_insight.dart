class BroInsight {
  final bool cached;
  final DateTime? generatedAt;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final Map<String, dynamic> metrics;
  final Map<String, dynamic> insight;

  BroInsight({
    required this.cached,
    required this.generatedAt,
    required this.periodStart,
    required this.periodEnd,
    required this.metrics,
    required this.insight,
  });

  factory BroInsight.fromMap(Map<String, dynamic> map) {
    return BroInsight(
      cached: map['cached'] == true,
      generatedAt: _parseDateTime(map['generated_at']),
      periodStart: _parseDateTime(map['period_start']),
      periodEnd: _parseDateTime(map['period_end']),
      metrics: _parseMap(map['metrics']),
      insight: _parseMap(map['insight']),
    );
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) {
      return null;
    }

    final text = value.toString().trim();

    if (text.isEmpty) {
      return null;
    }

    return DateTime.tryParse(text)?.toLocal();
  }

  static Map<String, dynamic> _parseMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }

    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return <String, dynamic>{};
  }

  String get headline {
    return insight['headline']?.toString() ?? 'Bro’s Insight';
  }

  String get summary {
    return insight['summary']?.toString() ?? '';
  }

  String get focusSessionAnalysis {
    return insight['focus_session_analysis']?.toString() ?? '';
  }

  String get taskCompletionAnalysis {
    return insight['task_completion_analysis']?.toString() ?? '';
  }

  String get nextWeekGoal {
    return insight['next_week_goal']?.toString() ?? '';
  }

  String get bigBroMessage {
    return insight['big_bro_message']?.toString() ?? '';
  }

  List<String> get wins {
    return _parseStringList(insight['wins']);
  }

  List<String> get improvementAreas {
    return _parseStringList(insight['improvement_areas']);
  }

  List<String> get recommendations {
    return _parseStringList(insight['recommendations']);
  }

  static List<String> _parseStringList(dynamic value) {
    if (value is List) {
      return value.map((item) => item.toString()).toList();
    }

    return <String>[];
  }
}
