extension DateLabels on DateTime {
  String get shortDate => '$month/$day/$year';

  String get clockTime {
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    final minutes = minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    return '$displayHour:$minutes $period';
  }

  String get isoDate {
    final yyyy = year.toString().padLeft(4, '0');
    final mm = month.toString().padLeft(2, '0');
    final dd = day.toString().padLeft(2, '0');
    return '$yyyy-$mm-$dd';
  }
}
