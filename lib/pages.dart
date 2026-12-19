part of 'main.dart';

extension Pages on Screen {
  Widget item(Bill b, {bool pop = false}) => ListTile(
      dense: true,
      minLeadingWidth: 32,
      horizontalTitleGap: 10,
      minVerticalPadding: 13,
      minTileHeight: 58,
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
          radius: 16, backgroundColor: bg, child: txt(emoji(b.label), 16)),
      title: Text(b.name,
          style: Compact.body, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${b.time.toString().substring(11, 16)}  |  ${b.note}',
          maxLines: 1, overflow: TextOverflow.ellipsis, style: Compact.detail),
      trailing: txt(
          '${b.type == expense ? "−" : b.type == income ? "+" : ""}¥${fmt(b.value)}',
          14,
          b.type == income
              ? orange
              : b.type == expense
                  ? blue
                  : gray,
          true),
      onTap: () {
        if (pop) Navigator.pop(context);
        manual(b);
      });
  Future<void> lookup(List<Bill> rows, String title) async {
    String q = '';
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (c) => StatefulBuilder(builder: (c, update) {
                  final found = rows
                      .where((b) =>
                          '${day(b.time)} ${b.label} ${b.note} ${money(b.value)}'
                              .contains(q))
                      .toList();
                  return Scaffold(
                      appBar: AppBar(
                          title: Text(title,
                              maxLines: 1, overflow: TextOverflow.ellipsis)),
                      body: SafeArea(
                          child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: Column(children: [
                                TextField(
                                    decoration: const InputDecoration(
                                        filled: true,
                                        fillColor: Colors.white,
                                        border: Compact.field,
                                        prefixIcon: Icon(Icons.search,
                                            size: Compact.symbol),
                                        hintText: '搜索日期、备注、分类或金额'),
                                    onChanged: (s) =>
                                        update(() => q = s.trim())),
                                Compact.sectionGap,
                                txt('${found.length} 笔   支出 ${fmt(total(found, expense))}   收入 ${fmt(total(found, income))}',
                                    12, gray),
                                Expanded(
                                    child: found.isEmpty
                                        ? Center(
                                            child: Text(
                                                q.isEmpty ? "暂无记录" : "没有匹配的记录",
                                                style: Compact.detail))
                                        : ListView.builder(
                                            itemCount: found.length,
                                            itemBuilder: (_, i) => Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      if (i == 0 ||
                                                          day(found[i - 1]
                                                                  .time) !=
                                                              day(found[i]
                                                                  .time))
                                                        Padding(
                                                            padding:
                                                                const EdgeInsets
                                                                    .only(
                                                                    top: 12),
                                                            child: txt(
                                                                day(found[i]
                                                                    .time),
                                                                12,
                                                                gray)),
                                                      item(found[i], pop: true)
                                                    ])))
                              ]))));
                })));
  }

  Future<void> calendar({bool details = false}) async {
    final d = await showDatePicker(
        context: context,
        initialDate: date,
        firstDate: DateTime(1900),
        lastDate: DateTime(2200, 12, 31));
    if (d != null) {
      refresh(() => date = d);
      if (details)
        await lookup(
            records.where((b) => day(b.time) == day(d)).toList(), day(d));
    }
  }

  void shift(int n) =>
      refresh(() => date = DateTime(date.year, date.month + n));
  Widget home() {
    final range = periodContaining(date, 1);
    final rows = records.where(
        (b) => !b.time.isBefore(range.start) && b.time.isBefore(range.end));
    final out = total(rows, expense), inc = total(rows, income);
    final group = <String, List<Bill>>{};
    for (final b in rows) {
      (group[day(b.time)] ??= []).add(b);
    }
    final days = group.values.toList();
    return ListView.builder(
        key: ValueKey('$book${date.month}${date.year}'),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        itemCount: 2 + days.length,
        itemBuilder: (c, i) {
          if (i == 0)
            return card(
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                InkWell(
                    onTap: () => calendar(),
                    child:
                        txt('${date.year}年${date.month}月 ﹀', 14, ink, false)),
                const Spacer(),
                IconButton(
                    onPressed: () => shift(-1),
                    icon: const Icon(Icons.chevron_left)),
                IconButton(
                    onPressed: () => shift(1),
                    icon: const Icon(Icons.chevron_right))
              ]),
              txt('▎月支出', 11.5, blue),
              Row(children: [
                Expanded(
                    child: FittedBox(
                        alignment: Alignment.centerLeft,
                        fit: BoxFit.scaleDown,
                        child: txt('¥ ${fmt(out)}', 23, ink, true))),
                IconButton(
                    onPressed: () => guard(() async {
                          await db.set('hidden', !hidden);
                          refresh(() => hidden = !hidden);
                        }),
                    icon: Icon(hidden ? Icons.visibility_off : Icons.visibility,
                        color: gray, size: 15)),
                IconButton(
                    onPressed: () => refresh(() {
                          tab = 1;
                          period = 1;
                        }),
                    icon: const Icon(Icons.donut_large, color: blue, size: 27))
              ]),
              const SizedBox(height: 5),
              Row(children: [
                for (final e in [
                  ('月收入', inc, orange),
                  ('月结余', inc - out, green)
                ])
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        txt('▎${e.$1}', 11.5, e.$3),
                        txt('¥ ${fmt(e.$2)}', 14, ink, false)
                      ]))
              ])
            ]));
          if (i == 1)
            return Column(children: [
              const SizedBox(height: 5),
              Row(children: [
                txt('记录明细', 15, ink, true),
                const Spacer(),
                IconButton(
                    onPressed: () => lookup(records, '全部记录'),
                    icon: const Icon(Icons.search)),
                IconButton(
                    onPressed: () => calendar(details: true),
                    icon: const Icon(Icons.calendar_month_outlined))
              ]),
              if (days.isEmpty)
                Padding(
                    padding: const EdgeInsets.all(30),
                    child: txt('本月暂无记录\n在下方输入「咖啡9元」试试', 13, gray))
            ]);
          final list = days[i - 2], d = list.first.time;
          return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: card(Column(children: [
                Row(children: [
                  txt('${d.month}月${d.day}日  周${"一二三四五六日"[d.weekday - 1]}', 13,
                      ink, true),
                  const Spacer(),
                  Flexible(
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: txt(
                              '支 ${fmt(total(list, expense))}  |  收 ${fmt(total(list, income))}',
                              11,
                              gray)))
                ]),
                for (final b in list) ...[
                  item(b),
                  if (b != list.last) const Divider(height: 1, color: bg)
                ]
              ])));
        });
  }

  Widget statsHeader() => SizedBox(
      width: double.infinity,
      height: 48,
      child: Stack(alignment: Alignment.center, children: [
        Text(tab == 1 ? '收支统计' : '我的',
            style: Compact.heading.copyWith(color: tab == 1 ? blue : ink)),
        Positioned(
            left: 4,
            child: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => refresh(() => tab = 0))),
        Positioned(
            right: 16,
            child: ConstrainedBox(
                constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * .29),
                child: TextButton(
                    onPressed: () => guard(chooseBook),
                    style: TextButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: ink,
                        minimumSize: const Size(64, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9))),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Flexible(
                          child: Text(book,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12))),
                      const Icon(Icons.expand_more, size: 16, color: gray)
                    ]))))
      ]));
  Widget pill(List<String> labels, int current, ValueChanged<int> change,
          {bool compact = false}) =>
      SizedBox(
          height: 48,
          child: Stack(alignment: Alignment.center, children: [
            Container(
                height: compact ? 31 : 37,
                decoration: BoxDecoration(
                    color: compact ? bg : const Color(0xffe2ecff),
                    borderRadius: BorderRadius.circular(24))),
            Row(children: [
              for (int i = 0; i < labels.length; i++)
                Expanded(
                    child: Semantics(
                        button: true,
                        selected: i == current,
                        child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => change(i),
                            child: Center(
                                child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 130),
                                    height: compact ? 25 : 31,
                                    margin: const EdgeInsets.symmetric(
                                        horizontal: 3),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                        color: i != current
                                            ? Colors.transparent
                                            : compact
                                                ? blue
                                                : Colors.white,
                                        borderRadius:
                                            BorderRadius.circular(20)),
                                    child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: txt(
                                            labels[i],
                                            compact ? 11 : 13,
                                            i == current
                                                ? (compact ? Colors.white : ink)
                                                : const Color(0xff72757e),
                                            i == current)))))))
            ])
          ]));
  Widget stats() {
    final start = switch (period) {
      0 => DateTime(date.year, date.month, date.day - date.weekday + 1),
      1 => periodContaining(date, 1).start,
      2 => DateTime(date.year),
      _ => custom!.start
    };
    final end = switch (period) {
      0 => DateTime(start.year, start.month, start.day + 7),
      1 => periodContaining(date, 1).end,
      2 => DateTime(date.year + 1),
      _ => DateTime(custom!.end.year, custom!.end.month, custom!.end.day + 1)
    };
    final rows = records
        .where(
            (b) => b.counted && !b.time.isBefore(start) && b.time.isBefore(end))
        .toList();
    final inc = total(rows, income),
        out = total(rows, expense),
        sum = total(rows, statType);
    final groups = <String, List<Bill>>{};
    for (final b in rows.where((b) => b.type == statType)) {
      (groups[b.cat] ??= []).add(b);
    }
    final series = StatSeries(start, end, DateTime.now(), rows);
    final rankType = rankMode == 0 ? expense : income;
    final ranked = rows.where((b) => b.type == rankType).toList()
      ..sort((a, b) {
        final result = b.value.compareTo(a.value);
        return result == 0 ? b.time.compareTo(a.time) : result;
      });
    final visible = series.buckets.reversed
        .where((v) => !v.date.isAfter(series.today) || v.bills.isNotEmpty)
        .toList();
    final cats = groups.entries
        .map((e) => (e.key, total(e.value, statType), e.value))
        .toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    final weights = cats.map((e) => e.$2 / sum).toList();
    void move(int n) => refresh(() {
          if (period == 0) date = date.add(Duration(days: 7 * n));
          if (period == 1) date = DateTime(date.year, date.month + n);
          if (period == 2) date = DateTime(date.year + n);
        });
    final title = period == 1
        ? '${date.year}年${date.month}月'
        : period == 2
            ? '${date.year}年'
            : '${day(start)} 至 ${day(end.subtract(const Duration(days: 1)))}';
    String price(int n) => '${n < 0 ? "−" : ""}¥ ${fmt(n.abs())}';
    final totals = [
      (expense, out, blue),
      (income, inc, orange),
      ('结余', inc - out, green)
    ];
    return CustomScrollView(slivers: [
      SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
          sliver: SliverList.list(children: [
            pill(['周', '月', '年', '自定义'], period, (i) async {
              if (i == 3) {
                final r = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2200, 12, 31),
                    initialDateRange: custom);
                if (r == null || !mounted) return;
                custom = r;
              }
              refresh(() => period = i);
            }),
            Row(children: [
              IconButton(
                  onPressed: period == 3 ? null : () => move(-1),
                  icon: const Icon(Icons.chevron_left, color: gray)),
              Expanded(
                  child: Center(
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: txt(
                              title,
                              period == 1 || period == 2 ? 15 : 13,
                              ink,
                              true)))),
              IconButton(
                  onPressed: period == 3 ? null : () => move(1),
                  icon: const Icon(Icons.chevron_right, color: gray))
            ]),
            card(
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(children: [
                      for (final e in totals) ...[
                        if (e != totals.first)
                          Container(
                              width: 1,
                              height: 30,
                              color: const Color(0xffeeeeef)),
                        Expanded(
                            child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: Column(children: [
                                  txt(e.$1, 12, gray),
                                  const SizedBox(height: 3),
                                  FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: txt(price(e.$2), 14, e.$3, true))
                                ])))
                      ]
                    ])),
                p: 7),
            gap,
            card(Column(children: [
              Row(children: [
                Expanded(
                    child: FittedBox(
                        alignment: Alignment.centerLeft,
                        fit: BoxFit.scaleDown,
                        child: txt('$statType分类构成', 14, ink, true))),
                SizedBox(
                    width: 118,
                    child: pill(
                        [expense, income],
                        statType == expense ? 0 : 1,
                        (i) =>
                            refresh(() => statType = i == 0 ? expense : income),
                        compact: true))
              ]),
              if (sum == 0)
                Padding(
                    padding: const EdgeInsets.all(32),
                    child: txt('该时段暂无$statType', 13, gray))
              else ...[
                SizedBox(
                    height: 182,
                    width: double.infinity,
                    child: CustomPaint(
                        painter: Ring(weights, [for (final c in cats) c.$1]),
                        child: Center(
                            child: SizedBox(
                                width: 82,
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      txt(statType, 11.5, gray),
                                      FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: txt(price(sum), 14, ink, true))
                                    ]))))),
                for (int i = 0; i < cats.length; i++)
                  InkWell(
                      onTap: () => lookup(cats[i].$3, cats[i].$1),
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 50),
                          child: Row(children: [
                            SizedBox(
                                width: 38,
                                child: Text(emoji(cats[i].$1),
                                    style: const TextStyle(
                                        fontSize: 20,
                                        fontFamily: 'Noto Color Emoji'))),
                            Expanded(
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                  Row(children: [
                                    Flexible(
                                        child: Text(cats[i].$1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: ink))),
                                    const SizedBox(width: 5),
                                    txt('${(weights[i] * 100).toStringAsFixed(2)}%',
                                        11, gray)
                                  ]),
                                  const SizedBox(height: 9),
                                  LinearProgressIndicator(
                                      value: weights[i],
                                      minHeight: 5,
                                      color: tone(i),
                                      backgroundColor: bg,
                                      borderRadius: BorderRadius.circular(8))
                                ])),
                            const SizedBox(width: 10),
                            SizedBox(
                                width: 84,
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: txt(price(cats[i].$2), 13, ink,
                                              true)),
                                      const SizedBox(height: 3),
                                      txt('${cats[i].$3.length}笔', 11, gray)
                                    ])),
                            const Icon(Icons.chevron_right,
                                color: gray, size: 15)
                          ])))
              ]
            ])),
            gap,
            trendCard(series, price),
            gap,
            Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(16))),
                child: statHeader(
                    '单笔${rankType}排行',
                    [expense, income],
                    rankMode,
                    (i) => refresh(() {
                          rankMode = i;
                          rankExpanded = false;
                        }))),
          ])),
      SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(
              itemCount:
                  rankExpanded ? ranked.length : math.min(5, ranked.length),
              itemBuilder: (_, i) => rankRow(ranked[i], i, price))),
      SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.list(children: [
            Container(
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius:
                        BorderRadius.vertical(bottom: Radius.circular(16))),
                child: ranked.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(16),
                        child: txt('暂无记录', 13, gray))
                    : ranked.length > 5
                        ? TextButton(
                            onPressed: () =>
                                refresh(() => rankExpanded = !rankExpanded),
                            child: Text(rankExpanded ? '收起' : '展开全部'))
                        : gap),
            gap,
            Container(
                padding: const EdgeInsets.all(15),
                decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(16))),
                child: txt('账单汇总', 14, ink, true)),
            summaryLine('日期', [expense, income, '结余'],
                tinted: true, bold: true),
            summaryLine('总计', [for (final e in totals) price(e.$2)],
                bold: true),
            summaryLine(
                '日均',
                [
                  for (final e in totals)
                    series.elapsed == 0
                        ? '—'
                        : price((e.$2 / series.elapsed).round())
                ],
                tinted: true,
                bold: true),
          ])),
      SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(
              itemCount: visible.length,
              itemBuilder: (_, i) {
                final v = visible[i];
                final label = series.label(v.date);
                return summaryLine(
                    label, [for (int k = 0; k < 3; k++) price(v.amount(k))],
                    tinted: i.isOdd, tap: () => lookup(v.bills, label));
              })),
      SliverToBoxAdapter(
          child: Container(
              height: 16,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                      BorderRadius.vertical(bottom: Radius.circular(16)))))
    ]);
  }
}

Color tone(int i) => const [
      blue,
      Color(0xff7296f5),
      Color(0xffaac0fc),
      Color(0xffdce7ff),
      green,
      orange
    ][i % 6];

class Ring extends CustomPainter {
  final List<double> weights;
  final List<String> names;
  Ring(this.weights, this.names);
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(72.0, size.width * .24);
    final stroke = radius * .31;
    final bounds = Rect.fromCircle(center: center, radius: radius - stroke / 2);
    final pins = <(int, Offset)>[];
    double angle = -math.pi / 2;
    for (int i = 0; i < weights.length; i++) {
      final sweep = weights[i] * 2 * math.pi;
      final gap = weights.length == 1 ? 0.0 : math.min(.009, sweep * .08);
      canvas.drawArc(
          bounds,
          angle + gap / 2,
          sweep - gap,
          false,
          Paint()
            ..color = tone(i)
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke);
      if (i < 6)
        pins.add((
          i,
          Offset.fromDirection(
              weights.length == 1 ? 0 : angle + sweep / 2, radius + 2)
        ));
      angle += sweep;
    }
    // Separate each side vertically, leaving space for small neighbouring slices.
    for (final side in [-1, 1]) {
      final group = pins.where((p) => (p.$2.dx < 0 ? -1 : 1) == side).toList()
        ..sort((a, b) => a.$2.dy.compareTo(b.$2.dy));
      double last = -120;
      for (int j = 0; j < group.length; j++) {
        final (i, point) = group[j];
        final y = (point.dy * 1.16)
            .clamp(
                math.max(-82.0, last + 17), 82.0 - 17 * (group.length - 1 - j))
            .toDouble();
        last = y;
        final edge = center + Offset(side * (radius + 8), y);
        final path = Path()
          ..moveTo(center.dx + point.dx, center.dy + point.dy)
          ..lineTo(center.dx + point.dx * 1.07, center.dy + y)
          ..lineTo(edge.dx, edge.dy);
        canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..color = tone(i)
              ..strokeWidth = .85);
        final text = TextPainter(
            text: TextSpan(
                style: const TextStyle(
                    fontFamily: 'Roboto',
                    color: ink,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600),
                children: [
                  TextSpan(text: names[i]),
                  TextSpan(
                      text: ' ${(weights[i] * 100).toStringAsFixed(2)}%',
                      style: const TextStyle(
                          color: gray, fontWeight: FontWeight.normal))
                ]),
            textDirection: TextDirection.ltr,
            maxLines: 1)
          ..layout();
        final space = center.dx - radius - 10;
        final scale = math.min(1.0, space / text.width);
        if (scale >= .78) {
          canvas.save();
          canvas.translate(edge.dx + (side > 0 ? 2 : -2 - text.width * scale),
              edge.dy - text.height * scale / 2);
          canvas.scale(scale);
          text.paint(canvas, Offset.zero);
          canvas.restore();
        } else {
          final short = TextPainter(
              text: TextSpan(
                  text:
                      '${names[i]}\n${(weights[i] * 100).toStringAsFixed(1)}%',
                  style: const TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 8,
                      height: 1,
                      color: ink)),
              textDirection: TextDirection.ltr,
              maxLines: 2,
              ellipsis: '…')
            ..layout(maxWidth: space);
          short.paint(
              canvas,
              Offset(edge.dx + (side > 0 ? 2 : -2 - short.width),
                  edge.dy - short.height / 2));
          short.dispose();
        }
        text.dispose();
      }
    }
  }

  @override
  bool shouldRepaint(Ring old) =>
      !listEquals(weights, old.weights) || !listEquals(names, old.names);
}
