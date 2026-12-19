import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jigezhang/ledger.dart';
import 'package:jigezhang/main.dart';

void main() {
  test('自然日与跨月汇总', () {
    final d = DateTime(2024, 2, 29);
    final rows = [
      Bill(time: d, value: 2300),
      Bill(time: d, value: 300, type: income)
    ];
    final m = StatSeries(
        DateTime(2024, 2), DateTime(2024, 3), DateTime(2024, 2, 19), rows);
    expect(m.elapsed, 19);
    expect(m.buckets.length, 29);
    expect(m.buckets.last.amount(2), -2000);
    expect(m.buckets.first.amount(2), 0);
    final y = StatSeries(DateTime(2024), DateTime(2025), DateTime(2025), rows);
    expect(y.elapsed, 366);
    expect(y.buckets.length, 12);
    expect(y.buckets[1].received, 300);
    expect(
        StatSeries(DateTime(2024), DateTime(2025), DateTime(2023), []).elapsed,
        0);
  });

  testWidgets('统计页四分类、日期和收支切换', (t) async {
    final dir =
        await t.runAsync(() => Directory.systemTemp.createTemp('jg-stats-'));
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        bridge, (call) async => call.method == 'dir' ? dir!.path : true);
    const font = String.fromEnvironment('TEST_FONT');
    const picture = String.fromEnvironment('STATS_PNG');
    if (font.isNotEmpty)
      await t.runAsync(() async {
        final bytes = await File(font).readAsBytes();
        await (FontLoader('Roboto')
              ..addFont(Future.value(ByteData.sublistView(bytes))))
            .load();
        final icons = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
        await (FontLoader('MaterialIcons')..addFont(Future.value(icons)))
            .load();
        final emoji = const String.fromEnvironment('EMOJI_FONT');
        if (emoji.isNotEmpty)
          await (FontLoader('Noto Color Emoji')
                ..addFont(Future.value(
                    ByteData.sublistView(await File(emoji).readAsBytes()))))
              .load();
      });
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 42, bottom: 20);
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
      t.view.resetPadding();
      messenger.setMockMethodCallHandler(bridge, null);
    });
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: const Personal()));
    final state = t.state<Screen>(find.byType(Home));
    for (int n = 0; n < 160 && !state.ready; n++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pump();
    }
    expect(state.ready, true);
    final time = DateTime(2026, 12, 18);
    state.refresh(() {
      state.date = time;
      state.tab = 1;
      state.all = [
        for (final e in [
          ('餐饮', 55000),
          ('休闲娱乐', 35000),
          ('购物', 7000),
          ('交通', 3000)
        ])
          Bill(time: time, cat: e.$1, value: e.$2),
        Bill(time: time, type: income, cat: '生活费', value: 48000)
      ];
    });
    await t.pumpAndSettle();
    expect(t.getRect(find.text('收支统计')).right,
        lessThan(t.getRect(find.text('总账本')).left));
    expect(find.text('55.00%'), findsOneWidget);
    expect(find.text('−¥ 520.00'), findsOneWidget);
    expect(t.getBottomLeft(find.text('交通')).dy + 25,
        lessThan(t.getTopLeft(find.byType(NavigationBar)).dy));
    if (picture.isNotEmpty) {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      await t.runAsync(() async {
        final img = await b.toImage(pixelRatio: 2);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        await File(picture).writeAsBytes(data!.buffer.asUint8List());
        img.dispose();
      });
    }
    await t.tap(find.text('收入').hitTestable().last);
    await t.pumpAndSettle();
    expect(find.text('收入分类构成'), findsOneWidget);
    expect(find.text('100.00%'), findsOneWidget);
    await t.tap(find.text('年'));
    await t.pumpAndSettle();
    expect(find.text('2026年'), findsOneWidget);
    await t.tap(find.byIcon(Icons.chevron_left).first);
    await t.pumpAndSettle();
    expect(find.text('该时段暂无收入'), findsOneWidget);
    await t.tap(find.text('自定义'));
    await t.pumpAndSettle();
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    Navigator.of(t.element(find.byType(DateRangePickerDialog))).pop();
    await t.pumpAndSettle();
    await t.tap(find.text('周'));
    await t.pumpAndSettle();
    expect(state.period, 0);
    t.view.physicalSize = const Size(320, 720);
    state.refresh(() {
      state.date = DateTime(2024, 2, 18);
      state.period = 1;
      state.all = [
        for (int i = 1; i <= 6; i++)
          Bill(
              time: state.date,
              cat: '餐饮',
              sub: '早餐',
              note: '早餐第$i笔',
              value: i * 100),
        Bill(time: state.date, cat: '工资', type: income, value: 1200),
        Bill(time: state.date, cat: '转账', type: transfer, value: 99999),
        Bill(time: state.date, cat: '其他', extra: {'计入收支': '否'}, value: 99999),
        Bill(time: state.date, book: '其他', value: 99999),
      ];
    });
    await t.pumpAndSettle();
    Future<void> show(Finder f) async {
      await t.scrollUntilVisible(f, 120,
          scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
    }

    await show(find.text('每日支出趋势'));
    await t.tap(find.text('结余').hitTestable().last);
    await t.pumpAndSettle();
    expect(find.text('每日结余趋势'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('trend-17')));
    await t.pumpAndSettle();
    expect(find.text('结余 −¥ 9.00'), findsOneWidget);
    await t.tap(find.text('结余 −¥ 9.00'));
    await t.pumpAndSettle();
    expect(find.textContaining('7 笔'), findsOneWidget);
    Navigator.of(t.element(find.byType(TextField))).pop();
    await t.pumpAndSettle();
    await show(find.text('单笔支出排行'));
    expect(find.text('早餐第6笔'), findsOneWidget);
    await t.tap(find.text('收入').hitTestable().first);
    await t.pumpAndSettle();
    expect(find.text('单笔收入排行'), findsOneWidget);
    expect(find.text('工资'), findsOneWidget);
    await t.tap(find.text('支出').hitTestable().first);
    await t.pumpAndSettle();
    await show(find.text('展开全部'));
    await t.tap(find.text('展开全部'));
    await t.pumpAndSettle();
    expect(find.text('早餐第1笔'), findsOneWidget);
    await show(find.text('收起'));
    await t.tap(find.text('收起'));
    await t.pumpAndSettle();
    await show(find.text('日均'));
    expect(find.text('¥ 0.72'), findsOneWidget);
    expect(find.text('−¥ 0.31'), findsOneWidget);
    await show(find.text('02.18'));
    await t.tap(find.text('02.18'));
    await t.pumpAndSettle();
    expect(find.textContaining('7 笔'), findsOneWidget);
    Navigator.of(t.element(find.byType(TextField))).pop();
    await t.pumpAndSettle();
    await t.pumpWidget(const SizedBox.shrink());
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
  });
}
