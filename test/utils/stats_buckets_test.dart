import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/utils/stats_buckets.dart';

void main() {
  final today = DateTime(2026, 1, 31, 15, 30);
  DateTime d(int y, int m, int day) => DateTime(y, m, day);

  group('historyBuckets', () {
    test('7 days: one bar per day, today last', () {
      final r = historyBuckets(
          {d(2026, 1, 31): 4, d(2026, 1, 25): 2, d(2026, 1, 24): 9},
          ChartRange.week,
          today);
      expect(r.unit, BucketUnit.day);
      expect(r.values, [2, 0, 0, 0, 0, 0, 4]);
      expect(r.buckets.first.start, d(2026, 1, 25));
    });

    test('3 months: 13 rolling weeks ending today', () {
      final r = historyBuckets({
        d(2026, 1, 31): 1,
        d(2026, 1, 25): 2, // same week as today
        d(2026, 1, 24): 3, // previous week
        d(2025, 11, 2): 5, // first day of the first week
        d(2025, 11, 1): 7, // out of range
      }, ChartRange.quarter, today);
      expect(r.unit, BucketUnit.week);
      expect(r.buckets.length, 13);
      expect(r.buckets.last.start, d(2026, 1, 25));
      expect(r.values.last, 3);
      expect(r.values[11], 3);
      expect(r.buckets.first.start, d(2025, 11, 2));
      expect(r.values.first, 5);
    });

    test('1 year: 12 calendar months ending this month', () {
      final r = historyBuckets({
        d(2026, 1, 1): 1,
        d(2026, 1, 31): 1,
        d(2025, 12, 31): 4,
        d(2025, 2, 1): 6,
        d(2025, 1, 31): 100, // out of range
      }, ChartRange.year, today);
      expect(r.unit, BucketUnit.month);
      expect(r.buckets.length, 12);
      expect(r.buckets.first.start, d(2025, 2, 1));
      expect(r.values.first, 6);
      expect(r.values[10], 4);
      expect(r.values.last, 2);
    });

    group('all time picks its unit from the span', () {
      test('empty history falls back to 7 days', () {
        final r = historyBuckets({}, ChartRange.allTime, today);
        expect(r.unit, BucketUnit.day);
        expect(r.buckets.length, 7);
      });

      test('10 days of data: days', () {
        final r =
            historyBuckets({d(2026, 1, 21): 3}, ChartRange.allTime, today);
        expect(r.unit, BucketUnit.day);
        expect(r.buckets.length, 11);
        expect(r.values.first, 3);
      });

      test('60 days of data: weeks', () {
        final r = historyBuckets({d(2025, 12, 2): 3, d(2026, 1, 31): 1},
            ChartRange.allTime, today);
        expect(r.unit, BucketUnit.week);
        expect(r.buckets.length, 9);
        expect(r.values.reduce((a, b) => a + b), 4);
      });

      test('a year of data: months', () {
        final r =
            historyBuckets({d(2025, 1, 15): 3}, ChartRange.allTime, today);
        expect(r.unit, BucketUnit.month);
        expect(r.buckets.length, 13);
        expect(r.values.first, 3);
      });

      test('3 years of data: years', () {
        final r = historyBuckets({d(2023, 3, 1): 3, d(2025, 6, 1): 2},
            ChartRange.allTime, today);
        expect(r.unit, BucketUnit.year);
        expect(r.values, [3, 0, 2, 0]);
      });

      test('days without answers do not stretch the span', () {
        final r = historyBuckets({d(2020, 1, 1): 0, d(2026, 1, 30): 1},
            ChartRange.allTime, today);
        expect(r.unit, BucketUnit.day);
      });
    });
  });

  group('forecastBuckets', () {
    test('7 days: today first, overdue included', () {
      final perDay = List<int>.generate(30, (i) => i);
      final r = forecastBuckets(perDay, ChartRange.week, today);
      expect(r.unit, BucketUnit.day);
      expect(r.values, [0, 1, 2, 3, 4, 5, 6]);
      expect(r.buckets.first.start, d(2026, 1, 31));
    });

    test('3 months: 13 rolling weeks from today', () {
      final days = forecastDays(ChartRange.quarter, today);
      expect(days, 91);
      final r = forecastBuckets(List.filled(days, 1), ChartRange.quarter, today);
      expect(r.buckets.length, 13);
      expect(r.values.every((v) => v == 7), isTrue);
    });

    test('1 year: rest of this month, then 11 calendar months', () {
      final days = forecastDays(ChartRange.year, today);
      expect(days, 335); // Jan 31 2026 up to Jan 1 2027
      final r = forecastBuckets(List.filled(days, 1), ChartRange.year, today);
      expect(r.unit, BucketUnit.month);
      expect(r.buckets.length, 12);
      expect(r.values.first, 1); // only Jan 31
      expect(r.values[1], 28); // February 2026
      expect(r.buckets[1].start, d(2026, 2, 1));
      expect(r.values.last, 31); // December 2026
      expect(r.values.reduce((a, b) => a + b), 1 + 334);
    });
  });
}
