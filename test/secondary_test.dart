import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jigezhang/ledger.dart';
import 'package:jigezhang/main.dart';

void main() {
  testWidgets('个人中心、管理面板、编辑与搜索的小屏布局', (t) async {
    final dir =
        await t.runAsync(() => Directory.systemTemp.createTemp('jg-stats-'));
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        bridge, (call) async => call.method == 'dir' ? dir!.path : true);
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 42, bottom: 20);
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
      t.view.resetPadding();
      messenger.setMockMethodCallHandler(bridge, null);
    });
    await t.pumpWidget(const Personal());
    final state = t.state<Screen>(find.byType(Home));
    for (int n = 0; n < 160 && !state.ready; n++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pump();
    }
    expect(state.ready, true);
    Future<void> frame([String? name]) async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull, reason: name);
    }

    Future<void> open(String text, String name) async {
      final row = find.text(text).last;
      await t.ensureVisible(row);
      await t.tap(row);
      await frame(name);
    }

    Future<void> close() async {
      Navigator.of(state.context).pop();
      await frame();
    }

    state.refresh(() => state.tab = 2);
    await frame('profile103');
    expect(t.getSize(find.widgetWithText(ListTile, '分类管理')).height,
        inInclusiveRange(48, 54));
    await open('账本管理', 'books103');
    await open('＋ 新建账本', 'new103');
    expect(find.byType(AlertDialog), findsOneWidget);
    await close();
    await open('分类管理', 'categories103');
    await open(state.categories.first, 'category103');
    await open('合并到其他分类', 'merge103');
    await close();
    await open('自动分类规则', 'rules103');
    await open('＋ 添加规则', 'keyword103');
    await close();
    await open('导出所有账本', 'export103');
    await close();
    await open('本地备份（最近7份）', 'backup103');
    await close();
    await open('关于记个账 · 1.0.3', 'about103');
    for (int i = 0;
        i < 30 && find.byType(SelectableText).evaluate().isEmpty;
        i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await frame();
    }
    expect(find.byType(SelectableText), findsWidgets);
    await frame('about103');
    await close();
    final bill = Bill(
        time: DateTime(2026, 12, 18, 9, 30),
        cat: '餐饮',
        value: 900,
        note: '咖啡9元');
    state.edit(bill, existing: true);
    await frame('edit103');
    await t.tap(find.byIcon(Icons.edit_calendar_outlined));
    await frame('date103');
    expect(find.byType(DatePickerDialog), findsOneWidget);
    Navigator.of(state.context).pop(bill.time);
    await frame('time103');
    expect(find.byType(TimePickerDialog), findsOneWidget);
    await close();
    await t.tap(find.byIcon(Icons.delete_outline));
    await frame('delete103');
    await close();
    await open('更多信息', 'extra103');
    await close();
    t.view.physicalSize = const Size(320, 640);
    state.lookup([bill], '全部记录');
    await frame('search103');
    await t.enterText(find.byType(TextField), '无结果');
    t.view.viewInsets = const FakeViewPadding(bottom: 250);
    await frame('empty103');
    expect(find.text('没有匹配的记录'), findsOneWidget);
    await close();
    state.prompt('一级分类/二级分类', '这是一个较长的一级分类名称/二级分类');
    await frame('keyboard103');
    t.view.resetViewInsets();
    await close();
    state.refresh(() => state.locked = true);
    await frame('lock103');
    await t.pumpWidget(const SizedBox.shrink());
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
  });
}
