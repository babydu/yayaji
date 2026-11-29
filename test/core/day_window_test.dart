import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/time/day_window.dart';

void main() {
  group('育儿日 06:00 分界', () {
    test('06:00 前后归属不同的育儿日', () {
      final before = DateTime(2026, 3, 18, 5, 59);
      final after = DateTime(2026, 3, 18, 6, 0);
      expect(parentingDayKey(before), '2026-03-17');
      expect(parentingDayKey(after), '2026-03-18');
    });

    test('跨午夜仍属于同一个育儿日', () {
      expect(parentingDayKey(DateTime(2026, 3, 18, 23, 59)), '2026-03-18');
      expect(parentingDayKey(DateTime(2026, 3, 19, 2, 30)), '2026-03-18');
    });

    test('05:59 与 00:30 同属前一天', () {
      expect(parentingDayKey(DateTime(2026, 3, 19, 0, 30)), '2026-03-18');
      expect(parentingDayKey(DateTime(2026, 3, 19, 5, 59)), '2026-03-18');
    });
  });

  group('育儿日窗口', () {
    test('dayStartOf 返回当天 06:00', () {
      final start = dayStartOf('2026-03-18');
      expect(start, DateTime(2026, 3, 18, 6));
    });

    test('shiftDayKey 跨月正确', () {
      expect(shiftDayKey('2026-03-01', -1), '2026-02-28');
      expect(shiftDayKey('2026-02-28', 1), '2026-03-01');
      expect(shiftDayKey('2026-12-31', 1), '2027-01-01');
    });

    test('recentDayKeys 含今天且从旧到新', () {
      final keys = recentDayKeys(7, now: DateTime(2026, 3, 18, 2, 0));
      expect(keys.length, 7);
      expect(keys.last, '2026-03-17');
      expect(keys.first, '2026-03-11');
    });
  });

  group('展示方式', () {
    test('年龄按自然日计算', () {
      expect(ageDaysOf('2026-02-04', now: DateTime(2026, 3, 18, 23, 0)), 42);
      expect(ageDaysOf('', now: DateTime(2026, 3, 18)), 0);
      expect(ageDaysOf('2026-04-01', now: DateTime(2026, 3, 18)), 0);
    });

    test('时长文案与数字裁剪', () {
      expect(durationText(45), '45 分');
      expect(durationText(90), '1 小时 30 分');
      expect(durationText(0), '0 分');
      expect(durationText(null), '—');
      expect(trimNumber(18.0), '18');
      expect(trimNumber(37.60), '37.6');
      expect(trimNumber(4.30, decimals: 2), '4.3');
    });
  });
}
