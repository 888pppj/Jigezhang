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
    await open(state.categories.first.split('/').first, '展开一级分类');
    await open(state.categories.first.split('/').last, 'category103');
    await open('合并到其他分类', 'merge103');
    await close();
    await open('自动分类规则', 'rules103');
    await open('＋ 添加规则', 'keyword103');
    await close();
    await open('导出所有账本', 'export103');
    await close();
    await open('本地备份（最近7份）', 'backup103');
    await close();
    await open('关于记个账 · 1.0.6', 'about106');
    for (int i = 0;
        i < 30 && find.byType(SelectableText).evaluate().isEmpty;
        i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await frame();
    }
    expect(find.byType(SelectableText), findsWidgets);
    await frame('about106');
    await close();
    final bill = Bill(
        time: DateTime(2026, 12, 18, 9, 30),
        cat: '餐饮',
        value: 900,
        note: '咖啡9元');
    state.edit(bill, existing: true);
    await frame('edit103');
    await open('餐饮', '选择支出分类');
    final sheet = t.widget<CategorySheet>(find.byType(CategorySheet));
    expect(sheet.paths, containsAll(['餐饮', '餐饮/咖啡']));
    expect(sheet.paths, isNot(contains('工资')));
    expect(sheet.paths, isNot(contains('奖金')));
    await open('餐饮', '展开餐饮');
    expect(find.text('✓ 只选餐饮'), findsOneWidget);
    await open('✓ 只选餐饮', '保留独立分类');
    expect(bill.label, '餐饮');
    await open('餐饮', '重新打开');
    expect(
        find.descendant(
            of: find.byType(CategorySheet), matching: find.byType(TextField)),
        findsNothing);
    await open('餐饮', '展开选择');
    await open('咖啡', '回填分类');
    expect(bill.label, '餐饮 / 咖啡');
    await open('餐饮 / 咖啡', '再次选择');
    await open('新分类', '分级新增');
    await t.enterText(find.byType(TextFormField).last, '甜品');
    await open('保存', '校验空一级分类');
    expect(find.textContaining('请填写一级分类'), findsOneWidget);
    await t.enterText(
        find
            .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(TextFormField))
            .first,
        '餐饮');
    await open('保存', '新分类回填');
    expect(bill.label, '餐饮 / 甜品');
    await open('餐饮 / 甜品', '未保存分类');
    await open('餐饮', '查看草稿分类');
    expect(find.text('✓ 甜品'), findsOneWidget);
    await close();
    expect(bill.label, '餐饮 / 甜品');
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
    state.all = [
      Bill(time: bill.time, cat: '交通', sub: '地铁'),
      bill,
      bill,
      Bill(time: bill.time, cat: '其他收入', sub: '报销', type: income),
      for (final parent in ['经营收入', '职业收入', '母婴', '宠物', '保险理财', '工资', '奖金'])
        Bill(time: bill.time, cat: parent, sub: '旧记录')
    ];
    final selection = state.chooseCategory(current: '经营收入/旧记录');
    await frame('全部分类');
    final paths = t.widget<CategorySheet>(find.byType(CategorySheet)).paths;
    expect(paths.where((s) => s.endsWith('/旧记录')), isEmpty);
    expect(state.records.where((b) => b.sub == '旧记录'), hasLength(7));
    expect(paths.take(3), ['交通/地铁', '餐饮/甜品', '其他收入/报销']);
    expect(find.text('餐饮'), findsOneWidget);
    expect(find.text('甜品'), findsNothing);
    expect(find.text('报销'), findsNothing);
    await open('餐饮', '展开');
    expect(find.text('甜品'), findsOneWidget);
    expect(find.text('咖啡'), findsOneWidget);
    await open('交通', '切换大类');
    expect(find.text('甜品'), findsNothing);
    expect(find.text('地铁'), findsOneWidget);
    await open('交通', '收起');
    expect(find.text('地铁'), findsNothing);
    await open('其他收入', '展开收入分类');
    await open('报销', '选择子类');
    expect(await selection, '其他收入/报销');
    state.all = [];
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
