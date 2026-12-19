part of 'main.dart';

int _days(DateTime a, DateTime b) {
  DateTime utc(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  return utc(b).difference(utc(a)).inDays;
}

class StatBucket {
  final DateTime date;
  final List<Bill> bills = [];
  int spent = 0, received = 0;
  StatBucket(this.date);
  void add(Bill b) {
    bills.add(b);
    if (b.type == expense) {
      spent += b.value;
    } else {
      received += b.value;
    }
  }

  int amount(int mode) => mode == 0
      ? spent
      : mode == 1
          ? received
          : received - spent;
}

class StatSeries {
  final DateTime start, end, today;
  final List<StatBucket> buckets = [];
  late final int elapsed;
  late final bool monthly, yearly;
  StatSeries(this.start, this.end, this.today, List<Bill> rows) {
    final length = _days(start, end);
    elapsed = (_days(start, today) + 1).clamp(0, length);
    yearly = length > 1096;
    monthly = !yearly && length > 62;
    DateTime key(DateTime d) =>
        DateTime(d.year, yearly ? 1 : d.month, monthly || yearly ? 1 : d.day);
    final map = <DateTime, StatBucket>{};
    for (var d = key(start);
        d.isBefore(end);
        d = yearly
            ? DateTime(d.year + 1)
            : monthly
                ? DateTime(d.year, d.month + 1)
                : DateTime(d.year, d.month, d.day + 1)) {
      map[d] = StatBucket(d);
    }
    for (final b in rows) {
      map[key(b.time)]!.add(b);
    }
    buckets.addAll(map.values);
  }
  String label(DateTime d) => yearly
      ? '${d.year}年'
      : monthly
          ? '${d.year}.${pad(d.month)}'
          : start.year != end.subtract(const Duration(days: 1)).year
              ? day(d)
              : '${pad(d.month)}.${pad(d.day)}';
}

extension StatCards on Screen {
  Widget statHeader(String title, List<String> options, int mode,
          ValueChanged<int> change) =>
      Row(children: [
        Expanded(
            child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: txt(title, 14, ink, true))),
        SizedBox(
            width: options.length == 3 ? 156 : 118,
            child: pill(options, mode, change, compact: true))
      ]);

  Widget trendCard(StatSeries data, String Function(int) price) {
    const labels = [expense, income, '结余'];
    final list = data.buckets;
    final unit = data.yearly
        ? '每年'
        : data.monthly
            ? '每月'
            : '每日';
    int selected = list.lastIndexWhere(
        (v) => !v.date.isAfter(data.today) || v.bills.isNotEmpty);
    final scope = (book, data.start, data.end);
    if (trendSelection?.$1 == scope) selected = trendSelection!.$2;
    if (selected < 0) selected = 0;
    return card(StatefulBuilder(
        key: ValueKey((book, data.start, data.end)),
        builder: (context, update) {
          final mode = trendMode;
          final values = [for (final b in list) b.amount(mode)];
          final top = values.fold<int>(0, math.max),
              bottom = values.fold<int>(0, math.min);
          final scale = 136 / math.max(1, top - bottom);
          final current = list[selected];
          final label = data.label(current.date);
          final color = [blue, orange, green][mode];
          final details = current.bills
              .where((b) => mode == 2 || b.type == labels[mode])
              .toList();
          return Column(children: [
            statHeader('$unit${labels[mode]}趋势', labels, mode,
                (i) => update(() => trendMode = i)),
            OutlinedButton(
                onPressed: () => lookup(details, label),
                style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xffe3e5ec))),
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      txt('$label  ', 12, gray),
                      txt('${labels[mode]} ${price(values[selected])}', 12, ink,
                          true),
                      const Icon(Icons.chevron_right, size: 16, color: gray)
                    ]))),
            gap,
            LayoutBuilder(builder: (context, box) {
              final width = math.max(box.maxWidth / list.length, 8.0);

              return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                      width: width * list.length,
                      child: Column(children: [
                        Row(children: [
                          for (int i = 0; i < list.length; i++)
                            Semantics(
                                button: true,
                                selected: selected == i,
                                label:
                                    '${data.label(list[i].date)} ${price(values[i])}',
                                child: GestureDetector(
                                    key: ValueKey('trend-$i'),
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => update(() {
                                          selected = i;
                                          trendSelection = (scope, i);
                                        }),
                                    child: SizedBox(
                                        width: width,
                                        height: 144,
                                        child: Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              Container(
                                                  width:
                                                      math.min(16, width * .65),
                                                  decoration: BoxDecoration(
                                                      color: selected == i
                                                          ? const Color(
                                                              0xffe6edff)
                                                          : bg,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8))),
                                              Positioned(
                                                  bottom: 4 - bottom * scale,
                                                  left: 0,
                                                  right: 0,
                                                  child: Container(
                                                      height: 1,
                                                      color: const Color(
                                                          0xffd1d5dd))),
                                              if (values[i] != 0)
                                                Positioned(
                                                    bottom: 4 +
                                                        (math.min(values[i], 0) -
                                                                bottom) *
                                                            scale,
                                                    child: Container(
                                                        width: math.min(
                                                            14, width * .58),
                                                        height: math.max(
                                                            1,
                                                            values[i].abs() *
                                                                scale),
                                                        decoration: BoxDecoration(
                                                            color: color.withValues(
                                                                alpha:
                                                                    selected == i
                                                                        ? 1
                                                                        : .68),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                    5))))
                                            ]))))
                        ]),
                        const SizedBox(height: 6),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              for (final i in {
                                0,
                                list.length ~/ 2,
                                list.length - 1
                              })
                                Flexible(
                                    child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: txt(data.label(list[i].date), 11,
                                            gray)))
                            ])
                      ])));
            }),
          ]);
        }));
  }

  Widget rankRow(Bill b, int i, String Function(int) price) => Material(
      color:
          i < 3 ? Color.lerp(Colors.white, blue, .08 - i * .025) : Colors.white,
      child: InkWell(
          onTap: () => manual(b),
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Row(children: [
                SizedBox(
                    width: 22,
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: txt('${i + 1}', 12, i < 3 ? blue : gray, true))),
                txt(emoji(b.label), 20),
                const SizedBox(width: 8),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(b.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600)),
                      Text(b.note.isEmpty ? day(b.time) : b.note,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Compact.detail)
                    ])),
                const SizedBox(width: 5),
                ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 94),
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: txt(price(b.value), 13, ink, true))),
                const Icon(Icons.chevron_right, size: 15, color: gray)
              ]))));

  Widget summaryLine(String label, List<String> amounts,
          {bool tinted = false, bool bold = false, VoidCallback? tap}) =>
      Material(
          color: tinted ? const Color(0xfff3f6ff) : Colors.white,
          child: InkWell(
              onTap: tap,
              child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  child: Row(children: [
                    for (int i = 0; i < 4; i++)
                      Expanded(
                          flex: i == 0 ? 3 : 5,
                          child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 2),
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: txt(
                                      i == 0 ? label : amounts[i - 1],
                                      12,
                                      i == 0 || label == '日期'
                                          ? ink
                                          : [blue, orange, green][i - 1],
                                      bold))))
                  ]))));
}
