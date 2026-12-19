import 'package:flutter_test/flutter_test.dart';
import 'package:jigezhang/ledger.dart';
import 'package:jigezhang/files.dart';
import 'package:jigezhang/upstream/month_range.dart';

void main() {
  final now = DateTime(2026, 1, 1, 12);
  final p = LocalTextParser([], {});
  Bill one(String s) => p.parse(s, now, defaultBook).single;
  test('人民币与日期', () {
    for (final s in ['咖啡9元', '咖啡9', '9元咖啡', '咖啡九块']) {
      final b = one(s);
      expect(b.value, 900);
      expect(b.label, '餐饮 / 咖啡');
    }
    expect(one('午饭十二块五').value, 1250);
    expect(one('肯德基9.9元').value, 990);
    expect(one('昨天咖啡9元').time, DateTime(2025, 12, 31, 12));
    expect(one('收到生活费500').type, income);
    expect(one('打车23').cat, '交通');
    expect(one('奶茶15块').name, '奶茶');
    expect(one('3月1日咖啡9元').time, DateTime(2026, 3, 1, 12));
    expect(periodContaining(now, 1).end, DateTime(2026, 2, 1));
  });
  test('歧义不入账', () {
    expect(one('咖啡').value, 0);
    expect(one('9元').cat, '');
    expect(one('陌生商品50').cat, '');
    expect(p.parse('早餐5元午饭15元', now, defaultBook).length, 2);
    expect(one('咖啡共多少钱9元').cat, '');
    expect(() => cents('0.009'), throwsFormatException);
  });
  test('自定义规则优先', () {
    final b = LocalTextParser([one('咖啡9元')], {'咖啡': '支出|饮品/热饮'})
        .parse('咖啡6元', now, defaultBook)
        .single;
    expect(b.name, '热饮');
  });
  test('重复笔数和换行备注', () {
    final b = one('咖啡9元')
      ..note = '多行\n含,逗号'
      ..extra['计入预算'] = '否';
    for (final x in [true, false]) {
      final bytes = exportRows(([b, b], x));
      final rows = parseFile(bytes);
      expect(rows.length, 2);
      expect(rows.first.origin, isNot(rows.last.origin));
      expect(rows.first.extra['计入预算'], '否');
      expect(rows.first.note, b.note);
      expect(parseFile(bytes).last.origin, rows.last.origin);
    }
  });
}
