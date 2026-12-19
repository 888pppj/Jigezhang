import 'dart:io';

import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:jigezhang/main.dart';
import 'package:jigezhang/updater.dart';

import 'updater_test.dart' show fixture;

class FakeUpdater extends UpdateClient {
  int count = 0;
  @override
  Future<UpdateRelease?> latest({String installed = currentVersion}) async {
    count++;
    return count == 1
        ? null
        : UpdateRelease.parse(fixture(), installed: '1.0.5');
  }

  int downloads = 0;
  @override
  Future<void> download(
      UpdateRelease r, Directory dir, void Function(int) progress) async {
    downloads++;
    if (downloads == 1) throw const SocketException('offline');
    progress(100);
  }
}

void main() {
  testWidgets('小屏离线录入、统计与账单管理', (t) async {
    final dir =
        await t.runAsync(() => Directory.systemTemp.createTemp('jg-ui-'));
    final client = FakeUpdater();
    int installs = 0;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(bridge, (call) async {
      if (call.method == 'installUpdate') return ++installs > 1;
      return call.method == 'dir' ? dir!.path : true;
    });
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
      messenger.setMockMethodCallHandler(bridge, null);
    });
    final boundary = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: boundary, child: const Personal()));
    Future<void> until(Finder finder) async {
      for (int n = 0; n < 150 && !finder.evaluate().isNotEmpty; n++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)));
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(finder, findsWidgets);
    }

    await until(find.byType(TextField));
    await t.enterText(find.byType(TextField), '咖啡9元');
    await t.pump();
    expect(find.textContaining('餐饮 / 咖啡'), findsOneWidget);
    await t.testTextInput.receiveAction(TextInputAction.send);
    await until(find.text('咖啡'));
    await t.pumpAndSettle();
    expect(find.text('¥ 9.00'), findsOneWidget);
    expect(t.widget<Text>(find.text('¥ 9.00')).style!.fontSize, 23);
    expect(t.widget<Text>(find.text('咖啡')).style!.fontSize, 14);
    expect(t.getSize(find.widgetWithText(ListTile, '咖啡')).height,
        inInclusiveRange(48, 64));
    await t.tap(find.byIcon(Icons.donut_large).first);
    await t.pumpAndSettle();
    expect(find.text('支出分类构成'), findsOneWidget);
    expect(find.textContaining('100.00%'), findsOneWidget);
    await t.tap(find.byIcon(Icons.face_outlined));
    await t.pumpAndSettle();
    expect(find.text('导入咔皮 Excel 或 CSV'), findsOneWidget);
    t.state<Screen>(find.byType(Home)).updater = client;
    await t.tap(find.text('检查更新'));
    await t.pumpAndSettle();
    expect(client.count, 1);
    expect(find.text('已是最新版本'), findsOneWidget);
    await t.tap(find.text('检查更新'));
    await t.pumpAndSettle();
    expect(find.text('新版说明'), findsOneWidget);
    await t.tap(find.text('稍后'));
    await t.pumpAndSettle();
    await t.tap(find.text('检查更新'));
    await t.pumpAndSettle();
    await t.tap(find.text('立即更新'));
    await t.pumpAndSettle();
    expect(find.text('下载失败，请检查网络或存储空间'), findsOneWidget);
    await t.tap(find.text('重试'));
    await until(find.text('请解锁后重新检查更新'));
    expect(installs, 0);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.tap(find.text('重试'));
    await until(find.text('继续安装'));
    await t.pumpAndSettle();
    expect(installs, 1);
    await t.tap(find.text('继续安装'));
    for (int i = 0; i < 60 && installs < 2; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await t.pump();
    }
    expect(installs, 2);
    await t.pumpAndSettle();
    expect(find.text('新版说明'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)));
  });
}
