import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/format/entry_text.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/models/entry.dart';
import 'package:yayangji/l10n/app_lang.dart';
import 'package:yayangji/l10n/formats.dart';
import 'package:yayangji/l10n/names.dart';
import 'package:yayangji/l10n/tr.dart';

import '../helpers/test_env.dart';

Entry _entry({
  String category = 'milk',
  String type = '配方奶',
  String typeKind = 'bottle',
  double amount = 120,
  String unit = 'ml',
  Map<String, String> attrs = const {},
  String customCategoryId = '',
  int? doseNo,
  String vaxName = '',
}) {
  final now = DateTime(2026, 3, 18, 15, 5);
  return Entry(
    id: 'e1',
    babyId: 'b1',
    category: category,
    type: type,
    typeKind: typeKind,
    amount: amount,
    unit: unit,
    customCategoryId: customCategoryId,
    vaxName: vaxName,
    doseNo: doseNo,
    ts: now.millisecondsSinceEpoch,
    dayKey: parentingDayKey(now),
    createdAt: now.millisecondsSinceEpoch,
    updatedAt: now.millisecondsSinceEpoch,
    attrs: attrs,
  );
}

void main() {
  setUp(() => setAppLang(AppLang.zh));
  tearDown(() => setAppLang(AppLang.zh));

  group('语言设置解析', () {
    test('缺省、非法值都回落简体中文', () {
      expect(AppLangSetting.resolve('', const []), AppLang.zh);
      expect(AppLangSetting.resolve('fr', const []), AppLang.zh);
      expect(AppLangSetting.resolve(AppLangSetting.zh, const []), AppLang.zh);
    });

    test('手动值直接生效', () {
      expect(AppLangSetting.resolve('en', const []), AppLang.en);
      expect(AppLangSetting.resolve('zh_TW', const []), AppLang.zhTw);
    });

    test('跟随系统：英文、繁体中文与其它语言的回落', () {
      expect(
        AppLangSetting.resolve('system', const [Locale('en', 'US')]),
        AppLang.en,
      );
      expect(
        AppLangSetting.resolve('system', const [Locale('zh', 'TW')]),
        AppLang.zhTw,
      );
      expect(
        AppLangSetting.resolve('system', const [Locale('zh', 'CN')]),
        AppLang.zh,
      );
      expect(
        AppLangSetting.resolve('system', const [Locale('ja', 'JP')]),
        AppLang.zh,
      );
    });
  });

  group('文案查表', () {
    test('三种语言与缺省回落', () {
      expect(tr('喂奶'), '喂奶');
      setAppLang(AppLang.en);
      expect(tr('喂奶'), 'Feeding');
      expect(tr('第 {n} 天', {'n': 3}), 'Day 3');
      setAppLang(AppLang.zhTw);
      expect(tr('喂奶'), '餵奶');
      setAppLang(AppLang.en);
      // 用户自定义内容不在词典里，原样返回，不会变成空串。
      expect(tr('抚触油'), '抚触油');
    });

    test('单复数与未提供占位符时保持原样', () {
      setAppLang(AppLang.en);
      expect(trn(1, '1 次', '{n} 次'), '1 time');
      expect(trn(3, '1 次', '{n} 次'), '3 times');
      expect(tr('第 {n} 天'), 'Day {n}');
    });
  });

  group('内置与自定义名称', () {
    test('内置名称跟随语言，自定义原样', () {
      setAppLang(AppLang.en);
      expect(displayCategoryLabel('milk'), 'Feeding');
      expect(displayType('配方奶'), 'Formula');
      expect(displayVax('乙肝疫苗'), 'Hepatitis B');
      expect(displayAttr('糊状'), 'Paste');
      expect(displayType('抚触油', builtin: false), '抚触油');
      expect(displayAttr('我的选项', builtin: false), '我的选项');
      expect(displayOperator('妈妈'), 'Mom');
      expect(displayOperator('奶奶'), '奶奶');
    });
  });

  group('老记录跨语言渲染', () {
    test('内置类别的中文快照按当前语言翻译', () {
      final e = _entry(attrs: const {'拍嗝': '已拍嗝'});
      expect(entryTitle(e), '喂奶 · 配方奶');
      setAppLang(AppLang.en);
      expect(entryTitle(e), 'Feeding · Formula');
      expect(entryValue(e), '120 ml');
      expect(entryMeta(e), 'Burped');
      setAppLang(AppLang.zhTw);
      expect(entryTitle(e), '餵奶 · 配方奶');
      expect(entryMeta(e), '已拍嗝');
    });

    test('自定义类别的原文快照不翻译、不变空', () {
      final e = _entry(
        category: 'custom',
        customCategoryId: 'c1',
        type: '抚触油',
        typeKind: 'count',
        amount: 2,
        unit: '次',
        attrs: const {'自定义选项': '自定义选项'},
      );
      setAppLang(AppLang.en);
      expect(entryTitle(e), '抚触油');
      expect(entryValue(e), '2 times');
      expect(entryMeta(e), '自定义选项');
      expect(categoryLabel(e), '抚触油');
    });

    test('疫苗、测量与未知类型都有非空展示', () {
      final vax = _entry(
        category: 'vax',
        type: '已接种',
        typeKind: 'done',
        vaxName: '乙肝疫苗',
        doseNo: 2,
        amount: 0,
        unit: '',
      );
      setAppLang(AppLang.en);
      expect(entryTitle(vax), 'Vaccines · Vaccinated · Hepatitis B');
      expect(entryValue(vax), 'Dose 2');

      final measure = _entry(
        category: 'measure',
        type: '身高体重头围',
        typeKind: 'measure',
        amount: 0,
        unit: '',
      );
      expect(entryValue(measure), '0 items');

      final unknown = _entry(type: '某种新类型');
      expect(entryTitle(unknown), 'Feeding · 某种新类型');
      expect(entryTitle(unknown).isNotEmpty, isTrue);
    });

    test('数量为空时用破折号而不是空串', () {
      final e = _entry(amount: 0, unit: '');
      expect(quantityText(e.amount, e.unit), '—');
      setAppLang(AppLang.en);
      expect(quantityText(e.amount, e.unit), '—');
    });
  });

  group('日期、时间与单位格式', () {
    test('英文日期与 12 小时制', () {
      setAppLang(AppLang.en);
      final d = DateTime(2026, 3, 18, 15, 5);
      expect(fmtMonthDay(d), 'Mar 18');
      expect(fmtWeekday(d), 'Wed');
      expect(fmtClock(d), '3:05 PM');
      expect(fmtDose(2), 'Dose 2');
      expect(fmtCount(3), '3 times');
      expect(fmtDuration(125), '2 hr 5 min');
      expect(fmtSide('左'), 'L');
    });

    test('简体与繁体保持原有中文格式', () {
      final d = DateTime(2026, 3, 18, 15, 5);
      expect(fmtMonthDay(d), '3 月 18 日');
      expect(fmtWeekday(d), '周三');
      expect(fmtClock(d), '15:05');
      expect(fmtDuration(125), '2 小时 5 分');
      setAppLang(AppLang.zhTw);
      expect(fmtWeekday(d), '週三');
      expect(fmtDuration(125), '2 小時 5 分');
    });
  });

  group('设置持久化与界面切换', () {
    test('默认中文，手动切换后写入设置', () async {
      final env = await createTestEnv();
      addTearDown(env.dispose);
      expect(env.state.langSetting, 'zh');
      expect(env.state.lang, AppLang.zh);

      await env.state.setLang('en');
      expect(env.state.langSetting, 'en');
      expect(env.state.lang, AppLang.en);
      expect(env.state.setting('lang'), 'en');

      await env.state.setLang('zh_TW');
      expect(env.state.lang, AppLang.zhTw);
      expect(env.state.setting('lang'), 'zh_TW');

      await env.state.setLang(AppLangSetting.system);
      expect(env.state.langSetting, 'system');
    });

    testWidgets('语言变化会触发界面重建并即时换文案', (tester) async {
      final notifier = ValueNotifier<AppLang>(AppLang.zh);
      addTearDown(notifier.dispose);

      await tester.pumpWidget(
        ListenableBuilder(
          listenable: notifier,
          builder: (context, _) {
            setAppLang(notifier.value);
            return MaterialApp(
              locale: notifier.value.locale,
              supportedLocales: AppLangSetting.supportedLocales,
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(body: Text(tr('喂奶'))),
            );
          },
        ),
      );
      expect(find.text('喂奶'), findsOneWidget);

      notifier.value = AppLang.en;
      await tester.pump();
      expect(find.text('Feeding'), findsOneWidget);
      expect(find.text('喂奶'), findsNothing);

      notifier.value = AppLang.zhTw;
      await tester.pump();
      expect(find.text('餵奶'), findsOneWidget);
    });
  });
}
