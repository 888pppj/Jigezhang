import 'ooxml.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:csv/csv.dart';
import 'upstream/parsers/generic_parser.dart';
import 'ledger.dart';

const headings = [
  '日期',
  '时间',
  '类型',
  '金额',
  '一级分类',
  '二级分类',
  '标签',
  '账户',
  '计入收支',
  '计入预算',
  '所属账本',
  '备注',
  '分摊明细',
  '转入账户',
  '转出账户'
];
const fields = ['标签', '账户', '计入收支', '计入预算', '分摊明细', '转入账户', '转出账户'];
List<String> columns(Bill b) => [
      day(b.time),
      b.time.toString().substring(11, 19),
      b.type,
      money(b.value),
      b.cat,
      b.sub,
      b.extra['标签'] ?? '',
      b.extra['账户'] ?? '',
      b.extra['计入收支'] ?? '是',
      b.extra['计入预算'] ?? '是',
      b.book,
      b.note,
      b.extra['分摊明细'] ?? '',
      b.extra['转入账户'] ?? '',
      b.extra['转出账户'] ?? ''
    ];
Uint8List exportRows((List<Bill>, bool) args) {
  final rows = [headings, ...args.$1.map(columns)];
  if (args.$2) {
    final x = Excel.createExcel();
    final sheet = x['收支账单'];
    x.delete('Sheet1');
    for (final row in rows) {
      sheet.appendRow(row.map((s) => TextCellValue(s)).toList());
    }
    return Uint8List.fromList(x.encode()!);
  }
  return Uint8List.fromList(
      utf8.encode('\uFEFF${const ListToCsvConverter().convert(rows)}'));
}

List<Bill> parseFile(Uint8List bytes) {
  final result = <Bill>[];
  final counts = <String, int>{};
  void table(List<List<String>> rows, bool transfers) {
    if (rows.isEmpty) return;
    final parser = GenericBillParser();
    final h = rows.first.map((s) => s.trim()).toList();
    final mapping = parser.mapColumns(h);
    if (!mapping.keys.toSet().containsAll(['type', 'date', 'amount']))
      throw const FormatException('未找到日期、类型和金额表头');
    for (var i = 1; i < rows.length; i++) {
      final r = rows[i];
      if (r.every((s) => s.trim().isEmpty)) continue;
      try {
        final v = parser.parseRow(r, mapping)!;
        String get(String k, [String fallback = '']) {
          final p = h.indexOf(k);
          return p >= 0 && p < r.length ? r[p] : fallback;
        }

        final when = h.contains('日期')
            ? '${get("日期")} ${get("时间", "00:00:00")}'
            : v['date'].toString();
        final dt = DateTime.parse(when.trim().replaceAll('/', '-'));
        if (RegExp(r'^\d{4}-\d\d-\d\d').hasMatch(when) &&
            !when.startsWith(day(dt))) throw const FormatException();
        final kind = transfers ? transfer : v['type'];
        final b = Bill(
            book: get('所属账本').isEmpty ? defaultBook : get('所属账本'),
            time: dt,
            type: kind,
            value: cents(v['amount'].toString().replaceAll(',', '')),
            cat: kind == transfer ? transfer : v['category'] ?? '',
            sub: v['sub_category'] ?? '',
            note: v['note'] ?? '',
            extra: {
              for (final k in fields) k: get(k, k.startsWith('计入') ? '是' : '')
            });
        b.validate();
        final k = hash(columns(b));
        b.origin = '$k-${counts.update(k, (n) => n + 1, ifAbsent: () => 1)}';
        result.add(b);
      } catch (_) {
        throw FormatException(
            '${transfers ? "转账" : "收支"}第${i + 1}行格式异常，请检查日期、金额和分类');
      }
    }
  }

  if (bytes.length > 2 && bytes[0] == 80 && bytes[1] == 75) {
    final x = sheets(bytes);
    table(x['收支账单'] ?? x.values.first, false);
    if (x.containsKey('内部转账')) table(x['内部转账']!, true);
  } else {
    final raw = utf8.decode(bytes).replaceAll('\r\n', '\n');
    table(
        const CsvToListConverter(
                eol: '\n', shouldParseNumbers: false, allowInvalid: false)
            .convert(raw)
            .map((r) => r.cast<String>())
            .toList(),
        false);
  }
  if (result.isEmpty) throw const FormatException('文件中没有可导入的账单');
  return result;
}
