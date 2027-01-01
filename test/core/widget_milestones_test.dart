import 'package:flutter_test/flutter_test.dart';
import 'package:yayaji/core/widget/widget_milestones.dart';

void main() {
  test('满月按自然月对日，月末自动收敛到当月最后一天', () {
    final jan15 = nextWidgetMilestone('2026-01-15', DateTime(2026, 1, 20));
    expect(jan15, isNotNull);
    expect(jan15!.labelKey, '满月');
    expect(jan15.date, DateTime(2026, 2, 15));
    expect(jan15.daysLeft, 26);

    // 1月31日出生的满月：2026-02-28
    final jan31 = nextWidgetMilestone('2026-01-31', DateTime(2026, 2, 10));
    expect(jan31!.labelKey, '满月');
    expect(jan31.date, DateTime(2026, 2, 28));

    // 闰年 1月31日 → 2028-02-29
    final leap = nextWidgetMilestone('2028-01-31', DateTime(2028, 2, 1));
    expect(leap!.date, DateTime(2028, 2, 29));
  });

  test('百天按出生第 100 天，周岁按对日', () {
    // 出生日为第 1 天：2026-03-18 + 99 天 = 2026-06-25
    final ms = nextWidgetMilestone('2026-03-18', DateTime(2026, 5, 1));
    expect(ms!.labelKey, '百天');
    expect(ms.date, DateTime(2026, 6, 25));

    final firstBirthday = nextWidgetMilestone(
      '2026-03-18',
      DateTime(2026, 6, 26),
    );
    expect(firstBirthday!.labelKey, '周岁');
    expect(firstBirthday.date, DateTime(2027, 3, 18));

    final two = nextWidgetMilestone('2026-03-18', DateTime(2027, 3, 19));
    expect(two!.labelKey, '{n} 周岁');
    expect(two.labelArgs['n'], 2);
    expect(two.daysLeft, 365);
  });

  test('出生当天显示距满月倒计时，空生日返回 null', () {
    final today = nextWidgetMilestone('2026-03-18', DateTime(2026, 3, 18));
    expect(today!.labelKey, '满月');
    expect(nextWidgetMilestone('', DateTime(2026, 3, 18)), isNull);
  });
}
