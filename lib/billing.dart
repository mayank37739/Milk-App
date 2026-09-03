class BillingCycle {
  const BillingCycle({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  bool contains(DateTime date) => !date.isBefore(start) && !date.isAfter(end);
}

DateTime clampDate(int year, int month, int day) {
  final lastDay = DateTime(year, month + 1, 0).day;
  final safeDay = day < 1 ? 1 : (day > lastDay ? lastDay : day);
  return DateTime(year, month, safeDay);
}

BillingCycle cycleBoundsFor(DateTime reference, int startDay, int endDay) {
  if (startDay <= endDay) {
    final start = clampDate(reference.year, reference.month, startDay);
    final end = clampDate(reference.year, reference.month, endDay);
    if (reference.isBefore(start)) {
      final previous = DateTime(reference.year, reference.month - 1);
      return BillingCycle(
        start: clampDate(previous.year, previous.month, startDay),
        end: clampDate(previous.year, previous.month, endDay),
      );
    }
    return BillingCycle(start: start, end: end);
  }

  final currentStart = clampDate(reference.year, reference.month, startDay);
  if (!reference.isBefore(currentStart)) {
    final nextMonth = DateTime(reference.year, reference.month + 1);
    return BillingCycle(
      start: currentStart,
      end: clampDate(nextMonth.year, nextMonth.month, endDay),
    );
  }

  final previousMonth = DateTime(reference.year, reference.month - 1);
  return BillingCycle(
    start: clampDate(previousMonth.year, previousMonth.month, startDay),
    end: clampDate(reference.year, reference.month, endDay),
  );
}

DateTime nextCycleReference(BillingCycle cycle) =>
    DateTime(cycle.end.year, cycle.end.month, cycle.end.day + 1);
