import 'dart:io';

import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:jigezhang/main.dart';

void main(){
 testWidgets('小屏离线录入、统计与账单管理',(t)async{
 final dir=await t.runAsync(()=>Directory.systemTemp.createTemp('jg-ui-'));
 final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
 messenger.setMockMethodCallHandler(bridge,(call)async=>call.method=='dir'?dir!.path:true);
 t.view.physicalSize=const Size(360,780);
 t.view.devicePixelRatio=1;
 addTearDown((){t.view.resetPhysicalSize();t.view.resetDevicePixelRatio();messenger.setMockMethodCallHandler(bridge,null);});
 final boundary=GlobalKey();
 await t.pumpWidget(RepaintBoundary(key:boundary,child:const Personal()));
 Future<void> until(Finder finder)async{
 for(int n=0;n<150&&!finder.evaluate().isNotEmpty;n++){
 await t.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:100)));
 await t.pump(const Duration(milliseconds:100));
 }
 expect(finder,findsWidgets);
 }
 await until(find.byType(TextField));
 await t.enterText(find.byType(TextField),'咖啡9元');
 await t.pump();
 expect(find.textContaining('餐饮 / 咖啡'),findsOneWidget);
 await t.testTextInput.receiveAction(TextInputAction.send);
 await until(find.text('咖啡'));
 await t.pumpAndSettle();
 expect(find.text('¥ 9.00'),findsOneWidget);
 await t.tap(find.byIcon(Icons.donut_large).first);
 await t.pumpAndSettle();
 expect(find.text('支出分类构成'),findsOneWidget);
 expect(find.textContaining('100.00%'),findsOneWidget);
 await t.tap(find.byIcon(Icons.face_outlined));
 await t.pumpAndSettle();
 expect(find.text('导入咔皮 Excel 或 CSV'),findsOneWidget);
 await t.pumpWidget(const SizedBox.shrink());
 await t.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:400)));
 });
}
