import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

// 咔皮使用非默认工作表名及不完整 dimension，按关系表与真实行读取。
Map<String, List<List<String>>> sheets(List<int> data) {
  final zip = ZipDecoder().decodeBytes(data);
  if (zip.files.fold<int>(0, (n, f) => n + f.size) > 67108864)
    throw const FormatException('解压后文件过大');
  XmlDocument xml(String name) =>
      XmlDocument.parse(utf8.decode(zip.findFile(name)!.content as List<int>));
  String text(XmlElement c) =>
      c.findAllElements('t').map((t) => t.innerText).join();
  final shared = zip.findFile('xl/sharedStrings.xml') == null
      ? <String>[]
      : xml('xl/sharedStrings.xml').findAllElements('si').map(text).toList();
  final links = {
    for (final el
        in xml('xl/_rels/workbook.xml.rels').findAllElements('Relationship'))
      el.getAttribute('Id'): el.getAttribute('Target')!
  };
  final result = <String, List<List<String>>>{};
  for (final s in xml('xl/workbook.xml').findAllElements('sheet')) {
    final name = s.getAttribute('name')!;
    final file =
        links[s.attributes.firstWhere((a) => a.name.local == 'id').value]!;
    final path =
        Uri.parse('file:///xl/workbook.xml').resolve(file).path.substring(1);
    final list = <List<String>>[];
    for (final r in xml(path).findAllElements('row')) {
      final row = <String>[];
      for (final c in r.findElements('c')) {
        int pos = 0;
        for (final v in (c.getAttribute('r') ?? '').codeUnits) {
          if (v < 65 || v > 90) break;
          pos = pos * 26 + v - 64;
        }
        if (pos > 256) throw const FormatException('列数过多');
        while (row.length < pos - 1) {
          row.add('');
        }
        final raw = c.getElement('v')?.innerText ?? '';
        row.add(switch (c.getAttribute('t')) {
          's' => shared[int.parse(raw)],
          'inlineStr' => text(c),
          _ => raw
        });
      }
      if (row.isNotEmpty) list.add(row);
    }
    result[name] = list;
  }
  return result;
}
