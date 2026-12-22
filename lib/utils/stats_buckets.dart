/// Groups per-day counts into the bars of a statistics chart.
///
/// All dates are local calendar dates built with `DateTime(y, m, d)`, so a
/// DST change never shifts a day.
library;

/// The range a statistics chart covers.
enum ChartRange { week, quarter, year, allTime }

/// What one bar of a chart stands for.
enum BucketUnit { day, week, month, year }

class ChartBucket {
  /// First calendar day the bucket covers.
  final DateTime start;
  final int value;
  const ChartBucket(this.start, this.value);
}

class ChartBuckets {
  final BucketUnit unit;
  final List<ChartBucket> buckets;
  const ChartBuckets(this.unit, this.buckets);

  List<int> get values => [for (final b in buckets) b.value];
}

DateTime _date(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime _addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

/// Whole calendar days from [a] to [b].
int _daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day)
        .difference(DateTime.utc(a.year, a.month, a.day))
        .inDays;

int _monthsBetween(DateTime a, DateTime b) =>
    (b.year - a.year) * 12 + b.month - a.month;

/// Past activity, oldest bucket first; the last bucket holds [today].
ChartBuckets historyBuckets(
    Map<DateTime, int> perDay, ChartRange range, DateTime today) {
  today = _date(today);
  final days = <DateTime, int>{
    for (final e in perDay.entries) _date(e.key): e.value,
  };
  int sumDays(DateTime from, DateTime toExclusive) {
    var total = 0;
    days.forEach((d, v) {
      if (!d.isBefore(from) && d.isBefore(toExclusive)) total += v;
    });
    return total;
  }

  ChartBuckets daily(int count) => ChartBuckets(BucketUnit.day, [
        for (var i = count - 1; i >= 0; i--)
          ChartBucket(_addDays(today, -i), days[_addDays(today, -i)] ?? 0),
      ]);

  ChartBuckets weekly(int count) => ChartBuckets(BucketUnit.week, [
        for (var i = count - 1; i >= 0; i--)
          ChartBucket(
            _addDays(today, -7 * i - 6),
            sumDays(_addDays(today, -7 * i - 6), _addDays(today, -7 * i + 1)),
          ),
      ]);

  ChartBuckets monthly(int count) => ChartBuckets(BucketUnit.month, [
        for (var i = count - 1; i >= 0; i--)
          ChartBucket(
            DateTime(today.year, today.month - i),
            sumDays(DateTime(today.year, today.month - i),
                DateTime(today.year, today.month - i + 1)),
          ),
      ]);

  ChartBuckets yearly(int count) => ChartBuckets(BucketUnit.year, [
        for (var i = count - 1; i >= 0; i--)
          ChartBucket(
            DateTime(today.year - i),
            sumDays(DateTime(today.year - i), DateTime(today.year - i + 1)),
          ),
      ]);

  switch (range) {
    case ChartRange.week:
      return daily(7);
    case ChartRange.quarter:
      return weekly(13);
    case ChartRange.year:
      return monthly(12);
    case ChartRange.allTime:
      final active = days.entries.where((e) => e.value > 0).map((e) => e.key);
      if (active.isEmpty) return daily(7);
      final first = active.reduce((a, b) => a.isBefore(b) ? a : b);
      final span = _daysBetween(first, today);
      if (span < 14) return daily(span < 7 ? 7 : span + 1);
      if (span < 91) return weekly(span ~/ 7 + 1);
      final months = _monthsBetween(first, today);
      if (months < 24) return monthly(months + 1);
      return yearly(today.year - first.year + 1);
  }
}

/// How many days of [SrsService.dueForecast] [forecastBuckets] needs.
int forecastDays(ChartRange range, DateTime today) {
  today = _date(today);
  return switch (range) {
    ChartRange.week => 7,
    ChartRange.quarter => 13 * 7,
    ChartRange.year || ChartRange.allTime =>
      _daysBetween(today, DateTime(today.year, today.month + 12)),
  };
}

/// Upcoming reviews, from a due forecast (index 0 is [today], overdue
/// included). The first bucket holds today.
ChartBuckets forecastBuckets(
    List<int> perDay, ChartRange range, DateTime today) {
  today = _date(today);
  int sum(int from, int to) {
    var total = 0;
    for (var i = from; i < to && i < perDay.length; i++) {
      total += perDay[i];
    }
    return total;
  }

  switch (range) {
    case ChartRange.week:
      return ChartBuckets(BucketUnit.day, [
        for (var i = 0; i < 7; i++) ChartBucket(_addDays(today, i), sum(i, i + 1)),
      ]);
    case ChartRange.quarter:
      return ChartBuckets(BucketUnit.week, [
        for (var i = 0; i < 13; i++)
          ChartBucket(_addDays(today, 7 * i), sum(7 * i, 7 * i + 7)),
      ]);
    case ChartRange.year:
    case ChartRange.allTime:
      return ChartBuckets(BucketUnit.month, [
        for (var i = 0; i < 12; i++)
          ChartBucket(
            i == 0 ? today : DateTime(today.year, today.month + i),
            sum(
              i == 0
                  ? 0
                  : _daysBetween(today, DateTime(today.year, today.month + i)),
              _daysBetween(today, DateTime(today.year, today.month + i + 1)),
            ),
          ),
      ]);
  }
}
