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
      title: txt(b.name, 14, ink),
      subtitle: Text('${b.time.toString().substring(11, 16)}  |  ${b.note}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: gray, fontSize: 11.5)),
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
                      appBar: AppBar(title: Text(title)),
                      body: SafeArea(
                          child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: Column(children: [
                                TextField(
                                    decoration: const InputDecoration(
                                        prefixIcon: Icon(Icons.search),
                                        hintText: '搜索日期、备注、分类或金额'),
                                    onChanged: (s) =>
                                        update(() => q = s.trim())),
                                gap,
                                txt('${found.length} 笔   支出 ${fmt(total(found, expense))}   收入 ${fmt(total(found, income))}',
                                    14, gray),
                                Expanded(
                                    child: ListView.builder(
                                        itemCount: found.length,
                                        itemBuilder: (_, i) => Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  if (i == 0 ||
                                                      day(found[i - 1].time) !=
                                                          day(found[i].time))
                                                    Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .only(top: 14),
                                                        child: txt(
                                                            day(found[i].time),
                                                            13,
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
                    child: txt('本月暂无记录\n在下方输入「咖啡9元」试试', 15, gray))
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

  Widget stats() {
    final start = switch (period) {
      0 => DateTime(date.year, date.month, date.day - date.weekday + 1),
      1 => periodContaining(date, 1).start,
      2 => DateTime(date.year),
      _ => custom!.start
    };
    final end = switch (period) {
      0 => start.add(const Duration(days: 7)),
      1 => periodContaining(date, 1).end,
      2 => DateTime(date.year + 1),
      _ => custom!.end.add(const Duration(days: 1))
    };
    final rows = records
        .where(
            (b) => b.counted && !b.time.isBefore(start) && b.time.isBefore(end))
        .toList();
    final inc = total(rows, income),
        out = total(rows, expense),
        sum = total(rows, statType);
    final groups = <String, List<Bill>>{}, trend = <int, int>{};
    for (final b in rows.where((b) => b.type == statType)) {
      (groups[b.cat] ??= []).add(b);
      trend.update(
          period == 2 ? b.time.month : b.time.difference(start).inDays + 1,
          (v) => v + b.value,
          ifAbsent: () => b.value);
    }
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
    return ListView(padding: const EdgeInsets.all(16), children: [
      SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [
            for (int i = 0; i < 4; i++)
              ButtonSegment(value: i, label: Text(['周', '月', '年', '自定义'][i]))
          ],
          selected: {period},
          onSelectionChanged: (v) async {
            if (v.first == 3) {
              final r = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(1900),
                  lastDate: DateTime(2200, 12, 31));
              if (r == null) return;
              custom = r;
            }
            refresh(() => period = v.first);
          }),
      gap,
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        IconButton(
            onPressed: period == 3 ? null : () => move(-1),
            icon: const Icon(Icons.chevron_left)),
        Flexible(
            child: txt(
                period == 1
                    ? '${date.year}年${date.month}月'
                    : period == 2
                        ? '${date.year}年'
                        : '${day(start)} 至 ${day(end.subtract(const Duration(days: 1)))}',
                16,
                ink,
                true)),
        IconButton(
            onPressed: period == 3 ? null : () => move(1),
            icon: const Icon(Icons.chevron_right))
      ]),
      gap,
      card(Row(children: [
        for (final e in [
          (expense, out, blue),
          (income, inc, orange),
          ('结余', inc - out, green)
        ])
          Expanded(
              child: Column(children: [
            txt(e.$1, 14, gray),
            FittedBox(child: txt('¥ ${fmt(e.$2)}', 17, e.$3, true))
          ]))
      ])),
      gap,
      card(Column(children: [
        Row(children: [
          Expanded(child: txt('$statType分类构成', 17, ink, true)),
          for (final t in [expense, income])
            ChoiceChip(
                showCheckmark: false,
                label: Text(t),
                selected: t == statType,
                onSelected: (_) => refresh(() => statType = t))
        ]),
        gap,
        if (sum == 0)
          Padding(
              padding: const EdgeInsets.all(36),
              child: txt('该时段暂无$statType', 15, gray))
        else ...[
          Center(
              child: CustomPaint(
                  painter: Ring(weights),
                  child: SizedBox.square(
                      dimension: 194,
                      child: Center(
                          child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                            txt(statType, 14, gray),
                            txt('¥ ${fmt(sum)}', 18, ink, true)
                          ]))))),
          gap,
          for (int i = 0; i < cats.length; i++)
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: txt(emoji(cats[i].$1), 22),
                title: txt(
                    '${cats[i].$1}  ${(weights[i] * 100).toStringAsFixed(2)}%',
                    14,
                    ink,
                    true),
                subtitle: LinearProgressIndicator(
                    value: weights[i],
                    color: tone(i),
                    backgroundColor: bg,
                    borderRadius: BorderRadius.circular(8)),
                trailing: Column(mainAxisSize: MainAxisSize.min, children: [
                  txt('¥ ${fmt(cats[i].$2)}', 15, ink, true),
                  txt('${cats[i].$3.length}笔  ›', 12, gray)
                ]),
                onTap: () => lookup(cats[i].$3, cats[i].$1))
        ]
      ])),
      if (sum > 0 && period != 3) ...[
        gap,
        card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          txt('$statType趋势', 17, ink, true),
          gap,
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (int i = 1;
                i <= (period == 2 ? 12 : end.difference(start).inDays);
                i++)
              Expanded(
                  child: Tooltip(
                      message:
                          '$i${period == 2 ? "月" : "日"}  ¥${fmt(trend[i] ?? 0)}',
                      child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          height: 2 +
                              90 *
                                  (trend[i] ?? 0) /
                                  trend.values.reduce(math.max),
                          decoration: BoxDecoration(
                              color: tone(1),
                              borderRadius: BorderRadius.circular(6)))))
          ]),
          txt(period == 2 ? '1月 — 12月' : '${day(start)} 起 · 按天', 12, gray)
        ]))
      ]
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
  Ring(this.weights);
  @override
  void paint(Canvas canvas, Size size) {
    double a = -math.pi / 2;
    for (int i = 0; i < weights.length; i++) {
      final sweep = weights[i] * 2 * math.pi;
      canvas.drawArc(
          (Offset.zero & size).deflate(15),
          a,
          sweep,
          false,
          Paint()
            ..color = tone(i)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 28);
      a += sweep;
    }
  }

  @override
  bool shouldRepaint(Ring old) => !listEquals(weights, old.weights);
}
