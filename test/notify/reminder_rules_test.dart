import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/health/health_rules.dart';
import 'package:yayangji/core/notify/reminder_rules.dart';
import 'package:yayangji/data/models/entry.dart';

Entry milkAt(DateTime at) => Entry(
      id: 'm1',
      babyId: 'b1',
      category: 'milk',
      type: '配方奶',
      typeKind: 'bottle',
      amount: 120,
      unit: 'ml',
      ts: at.millisecondsSinceEpoch,
      dayKey: '2026-03-18',
      createdAt: at.millisecondsSinceEpoch,
      updatedAt: at.millisecondsSinceEpoch,
    );

VaxItem vax({int dueDays = 2, int dose = 2, String name = '乙肝疫苗'}) => VaxItem(
      name: name,
      dose: dose,
      due: '2026-03-20',
      dueDays: dueDays,
      reminderDate: '2026-03-17',
      lastDate: '2026-01-10',
      sourceId: 'v1',
      status: 'upcoming',
    );

VaxPlan planWith(VaxItem? next) => VaxPlan(
      items: next == null ? const [] : [next],
      done: const [],
      delayed: const [],
      booked: const [],
      overdue: const [],
      upcoming: next == null ? const [] : [next],
      next: next,
    );

void main() {
  test('夜间静默窗口跨零点判断正确', () {
    bool quiet(DateTime now, {int start = 22, int end = 6}) =>
        inQuietHours(now, startHour: start, endHour: end);

    expect(quiet(DateTime(2026, 3, 18, 23, 30)), isTrue);
    expect(quiet(DateTime(2026, 3, 19, 5, 59)), isTrue);
    expect(quiet(DateTime(2026, 3, 19, 6, 0)), isFalse);
    expect(quiet(DateTime(2026, 3, 18, 21, 59)), isFalse);
    expect(quiet(DateTime(2026, 3, 18, 12, 0)), isFalse);
    // 起止相同表示不启用静默。
    expect(quiet(DateTime(2026, 3, 18, 23, 0), start: 8, end: 8), isFalse);
    // 非跨零点区间。
    expect(quiet(DateTime(2026, 3, 18, 13, 0), start: 12, end: 14), isTrue);
    expect(quiet(DateTime(2026, 3, 18, 14, 0), start: 12, end: 14), isFalse);

    expect(quietRangeText(22, 6), '22:00 – 06:00');
    expect(quietRangeText(23, 7), '23:00 – 07:00');
  });

  test('喂养间隔：只在期望时间前 10 分钟到超时 20 分钟内提醒', () {
    final last = milkAt(DateTime(2026, 3, 18, 18));
    bool due(int hour, int minute) =>
        feedReminderFor(lastMilk: last, now: DateTime(2026, 3, 18, hour, minute)) !=
        null;

    expect(due(20, 19), isFalse);
    expect(due(20, 20), isTrue);
    expect(due(20, 29), isTrue);
    expect(due(20, 50), isTrue);
    expect(due(20, 51), isFalse);

    final reminder = feedReminderFor(
      lastMilk: last,
      now: DateTime(2026, 3, 18, 20, 29),
    )!;
    expect(reminder.title, '该喂奶了');
    expect(reminder.body, '上次 18:00 · 需要时 20:30 · 已等 2 小时 29 分');
    expect(reminder.dueTs, DateTime(2026, 3, 18, 20, 30).millisecondsSinceEpoch);
  });

  test('用药提醒：有常规补剂历史、今天没记、20 点后', () {
    final evening = DateTime(2026, 3, 18, 20, 5);
    expect(
      medReminderDue(now: evening, hasRoutineHistory: true, hasRoutineToday: false),
      isTrue,
    );
    expect(
      medReminderDue(
        now: DateTime(2026, 3, 18, 19, 59),
        hasRoutineHistory: true,
        hasRoutineToday: false,
      ),
      isFalse,
    );
    expect(
      medReminderDue(now: evening, hasRoutineHistory: true, hasRoutineToday: true),
      isFalse,
    );
    expect(
      medReminderDue(now: evening, hasRoutineHistory: false, hasRoutineToday: false),
      isFalse,
    );
  });

  test('疫苗提醒：进入提前天数且 08:00 之后才推', () {
    expect(
      vaxReminderDue(
        plan: planWith(vax(dueDays: 3)),
        leadDays: 3,
        now: DateTime(2026, 3, 18, 8),
      ),
      isTrue,
    );
    expect(
      vaxReminderDue(
        plan: planWith(vax(dueDays: 4)),
        leadDays: 3,
        now: DateTime(2026, 3, 18, 9),
      ),
      isFalse,
    );
    expect(
      vaxReminderDue(
        plan: planWith(vax(dueDays: 1)),
        leadDays: 3,
        now: DateTime(2026, 3, 18, 7, 59),
      ),
      isFalse,
    );
    expect(
      vaxReminderDue(plan: planWith(null), leadDays: 3, now: DateTime(2026, 3, 18, 9)),
      isFalse,
    );

    expect(
      vaxReminderBody(babyName: '小满', item: vax(dueDays: 2)),
      '「小满」乙肝疫苗 第 2 剂 · 还有 2 天应种 · 提醒日 2026-03-17',
    );
    expect(
      vaxReminderBody(babyName: '小满', item: vax(dueDays: 0)),
      contains('今天应种'),
    );
    expect(
      vaxReminderBody(babyName: '小满', item: vax(dueDays: -3)),
      contains('已逾期 3 天'),
    );
  });
}
