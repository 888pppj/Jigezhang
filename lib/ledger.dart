import 'dart:convert';
import 'package:crypto/crypto.dart';

String pad(int n) => n.toString().padLeft(2, '0');
String day(DateTime d) => d.toString().substring(0, 10);
String money(int v) =>
    '${v < 0 ? "-" : ""}${v.abs() ~/ 100}.${pad(v.abs() % 100)}';
int cents(String s) {
  final a = s.trim().split('.');
  if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(s.trim()))
    throw const FormatException('金额须精确到分');
  final v = int.parse(a.first) * 100 +
      (a.length == 1 ? 0 : int.parse(a.last.padRight(2, '0')));
  if (v <= 0) throw const FormatException('金额必须大于零');
  return v;
}

const expense = '支出', income = '收入', transfer = '转账', defaultBook = '总账本';
typedef Json = Map<String, dynamic>;
String hash(Object a) => sha256.convert(utf8.encode(jsonEncode(a))).toString();

class Bill {
  String id, book, type, cat, sub, note, origin, batch;
  int value;
  DateTime time;
  Map<String, String> extra;
  Bill(
      {this.id = '',
      this.book = defaultBook,
      this.type = expense,
      this.cat = '',
      this.sub = '',
      this.note = '',
      this.value = 0,
      required this.time,
      this.origin = '',
      this.batch = '',
      Map<String, String>? extra})
      : extra = extra ?? {};
  String get name => sub.isEmpty ? cat : sub;
  bool get counted => type != transfer && extra['计入收支'] != '否';
  String get label => sub.isEmpty ? cat : '$cat / $sub';
  Json json() => {
        'id': id,
        'book': book,
        'type': type,
        'cat': cat,
        'sub': sub,
        'note': note,
        'value': value,
        'time': time.toIso8601String(),
        'extra': extra,
        'origin': origin,
        'batch': batch
      };
  factory Bill.read(Json j) => Bill(
      id: j['id'],
      book: j['book'],
      type: j['type'],
      cat: j['cat'],
      sub: j['sub'],
      note: j['note'],
      value: j['value'],
      time: DateTime.parse(j['time']),
      extra: Map<String, String>.from(j['extra']),
      origin: j['origin'],
      batch: j['batch']);
  void validate() {
    if (![expense, income, transfer].contains(type) ||
        cat.trim().isEmpty ||
        book.trim().isEmpty ||
        value <= 0 ||
        value > 999999999999 ||
        time.year < 1900 ||
        time.year > 2200) throw const FormatException('请核对分类、日期和金额');
  }
}

int total(Iterable<Bill> bills, String type) => bills
    .where((b) => b.counted && b.type == type)
    .fold<int>(0, (a, b) => a + b.value);
const defaults = <String, String>{
  '咖啡': '餐饮/咖啡',
  '拿铁': '餐饮/咖啡',
  '奶茶': '餐饮/奶茶',
  '肯德基': '餐饮/快餐',
  '麦当劳': '餐饮/快餐',
  '早餐': '餐饮/早餐',
  '早饭': '餐饮/早餐',
  '午饭': '餐饮/午饭',
  '午餐': '餐饮/午饭',
  '晚餐': '餐饮/晚饭',
  '晚饭': '餐饮/晚饭',
  '外卖': '餐饮/外卖',
  '打车': '交通/打车',
  '地铁': '交通/地铁',
  '公交': '交通/公交',
  '衣服': '购物/服饰',
  '日用品': '购物/生活用品',
  '电影': '休闲娱乐/电影',
  '房租': '住房/房租',
  '生活费': '生活费',
  '工资': '工资',
  '奖金': '奖金'
};
String keyOf(String s) => s
    .replaceAll(
        RegExp(
            r'\d+(?:\.\d+)?|[零一二三四五六七八九十百千两]+(?=[块元毛角])|今天|昨天|前天|收到|收入|支出|花了|付了|[元块毛角￥¥+，。,\s]'),
        '')
    .trim();
String chinese(String s) {
  int n = 0, a = 0;
  for (final c in s.replaceAll('两', '二').split('')) {
    final unit = {'十': 10, '百': 100, '千': 1000}[c];
    if (unit != null) {
      n += (a == 0 ? 1 : a) * unit;
      a = 0;
    } else {
      a = '零一二三四五六七八九'.indexOf(c);
    }
  }
  return (n + a).toString();
}

class LocalTextParser {
  final Map<String, String> rules;
  final history = <String, Map<String, int>>{};
  LocalTextParser(Iterable<Bill> bills, this.rules) {
    for (final b in bills.where((b) => b.type != transfer)) {
      for (final k in {keyOf(b.note), b.name}) {
        if (k.isEmpty) continue;
        (history[k] ??= {}).update('${b.type}|${b.cat}/${b.sub}', (v) => v + 1,
            ifAbsent: () => 1);
      }
    }
  }
  static final amount = RegExp(
      r'(?:\d+(?:\.\d+)?|[零一二三四五六七八九十百千两]+(?=[元块]))(?:[元块](?:[零一二三四五六七八九两\d][毛角]?)?)?');
  List<Bill> parse(String input, DateTime now, String book) {
    var text = input.trim().replaceAll(' ', '');
    var dt = DateTime(
        now.year,
        now.month,
        now.day -
            (text.contains('前天')
                ? 2
                : text.contains('昨天')
                    ? 1
                    : 0),
        now.hour,
        now.minute,
        now.second);
    final date = RegExp(r'(?:(\d{4})[年/-])?(\d{1,2})[月/-](\d{1,2})[日号]?')
        .firstMatch(text);
    bool unsure =
        RegExp(r'[?？=×*]|退款|一共|总共|余额|还剩|上周|明天|多少|不是|撤销|修改|转账|[负减]|^\-|[０-９]')
            .hasMatch(text);
    if (date != null) {
      final m = int.parse(date[2]!), d = int.parse(date[3]!);
      dt = DateTime(
          int.parse(date[1] ?? '${now.year}'), m, d, now.hour, now.minute);
      unsure |= m != dt.month || d != dt.day;
      text = text.replaceFirst(date[0]!, '');
    }
    final matches = amount.allMatches(text).toList();
    final result = <Bill>[];
    int start = 0;
    for (int i = 0; i < (matches.isEmpty ? 1 : matches.length); i++) {
      final m = matches.isEmpty ? null : matches[i];
      final end = i == matches.length - 1 || m == null ? text.length : m.end;
      final part =
          text.substring(start, end).replaceFirst(RegExp(r'^[,，、;；]'), '');
      start = end;
      final key = keyOf(m == null ? part : part.replaceFirst(m[0]!, ''));
      final b = Bill(
          time: dt, book: book, note: matches.length > 1 ? part : input.trim());
      if (m != null) {
        final raw = m[0]!
            .replaceAllMapped(
                RegExp('[零一二三四五六七八九十百千两]+'), (m) => chinese(m[0]!))
            .replaceAll(RegExp('[角毛]'), '')
            .replaceAll(RegExp('[元块]'), '.')
            .replaceFirst(RegExp(r'\.$'), '');

        try {
          b.value = cents(raw);
        } on FormatException {
          b.value = 0;
        }
      }
      final freq = history[key]?.entries.toList()
        ?..sort((a, b) => b.value.compareTo(a.value));
      String? choice = rules[key];
      if (choice == null &&
          freq != null &&
          freq.isNotEmpty &&
          (freq.length == 1 || freq.first.value > freq[1].value))
        choice = freq.first.key;
      final inc = RegExp('收到|收入|到账').hasMatch(part);
      b.type = inc
          ? income
          : choice?.split('|').first ??
              (['工资', '奖金'].contains(key) ? income : expense);
      if (RegExp('支出|花了|付了').hasMatch(part)) b.type = expense;
      final name = choice?.split('|').last ?? defaults[key];
      if (name != null &&
          !unsure &&
          !(inc && choice == null && !['生活费', '工资', '奖金'].contains(key)) &&
          key.isNotEmpty &&
          !(inc && choice?.startsWith(expense) == true)) {
        b.cat = name.split('/').first;
        b.sub = name.contains('/') ? name.split('/').last : '';
      }
      result.add(b);
    }
    return result;
  }
}
