part of 'main.dart';

extension CategoryActions on Screen {
  Future<String?> categoryName(BuildContext host, [String initial = '']) {
    var parent = initial.split('/').first,
        child = initial.contains('/') ? initial.split('/').last : '';
    String? error;
    return showDialog<String>(
        context: host,
        builder: (ctx) => StatefulBuilder(
            builder: (c, set) => Compact.dialog(
                    initial.isEmpty ? '新分类' : '新分类名称',
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      TextFormField(
                          initialValue: parent,
                          autofocus: true,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: '一级分类'),
                          onChanged: (s) => parent = s),
                      TextFormField(
                          initialValue: child,
                          decoration:
                              const InputDecoration(labelText: '二级分类（选填）'),
                          onChanged: (s) => child = s),
                      if (error != null) txt(error!, 12, Colors.red)
                    ]),
                    [
                      TextButton(
                          onPressed: () => Navigator.pop(c),
                          child: const Text('取消')),
                      FilledButton(
                          onPressed: () {
                            final a = parent.trim(), b = child.trim();
                            final path = b.isEmpty ? a : '$a/$b';
                            if (a.isEmpty ||
                                RegExp(r'[/|]').hasMatch(a + b) ||
                                path.characters.length > 24 ||
                                a == transfer) {
                              set(() =>
                                  error = '请填写一级分类，不能用“转账”、/ 或 |，总长最多 24 字');
                              return;
                            }
                            Navigator.pop(c, path);
                          },
                          child: const Text('保存'))
                    ])));
  }

  Future<String?> chooseCategory(
      {String title = '分类',
      String current = '',
      String? exclude,
      bool allowNew = false}) {
    // Only filter the picker. Keep historical labels and persisted category order.
    const hiddenParents = {'工资', '奖金', '母婴', '保险理财', '宠物', '职业收入', '经营收入'};
    final paths = <String>{...categories, if (current.isNotEmpty) current}
        .toList()
      ..removeWhere((s) =>
          s == exclude ||
          s.trim().isEmpty ||
          hiddenParents.contains(s.split("/").first.trim()));
    return showModalBottomSheet<String>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (c) => CategorySheet(
            title: title,
            paths: paths,
            current: current,
            create: allowNew ? () => categoryName(c) : null));
  }
}

class CategorySheet extends StatefulWidget {
  const CategorySheet(
      {super.key,
      required this.title,
      required this.paths,
      required this.current,
      this.create});
  final String title, current;
  final List<String> paths;
  final Future<String?> Function()? create;
  @override
  State<CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<CategorySheet> {
  String? opened;
  final expandedHeader = GlobalKey();

  void toggle(String parent) {
    setState(() => opened = opened == parent ? null : parent);
    if (opened == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final header = expandedHeader.currentContext;
      if (header != null)
        Scrollable.ensureVisible(header,
            alignment: 0.1,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut);
    });
  }

  Widget tile(String path, double width) {
    final slash = path.indexOf('/');
    final selected = path == widget.current;
    return SizedBox(
        width: width,
        child: TextButton(
            style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                minimumSize: const Size(0, 44),
                backgroundColor: selected ? const Color(0xffeaf0ff) : bg,
                foregroundColor: selected ? blue : ink,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: selected
                        ? const BorderSide(color: blue)
                        : BorderSide.none)),
            onPressed: () => Navigator.pop(context, path),
            child: Text(
                '${selected ? "✓ " : ""}${slash < 0 ? "只选$path" : path.substring(slash + 1)}',
                textAlign: TextAlign.center)));
  }

  Widget group(String parent, List<String> paths, double width) {
    final count = paths.length - (paths.contains(parent) ? 1 : 0);
    final expanded = count > 0 && opened == parent;
    final selected = paths.contains(widget.current);
    final color = selected || expanded ? blue : ink;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      InkWell(
          key: expanded ? expandedHeader : null,
          onTap: count == 0
              ? () => Navigator.pop(context, parent)
              : () => toggle(parent),
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
              child: Row(children: [
                Expanded(child: txt(parent, 15, color, true)),
                if (selected) const Icon(Icons.check, size: 16, color: blue),
                const SizedBox(width: 8),
                if (count > 0) Text('$count', style: Compact.detail),
                Icon(
                    count == 0
                        ? Icons.chevron_right
                        : expanded
                            ? Icons.expand_less
                            : Icons.expand_more,
                    size: 20,
                    color: expanded ? blue : gray)
              ], mainAxisAlignment: MainAxisAlignment.start))),
      if (expanded)
        Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final path in paths) tile(path, width)])),
      Compact.divider
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<String>>{};
    for (final path in widget.paths) {
      (groups[path.split('/').first] ??= []).add(path);
    }
    return Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
            top: false,
            child: SizedBox(
                height: MediaQuery.sizeOf(context).height * .76,
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(children: [
                      Row(children: [
                        Expanded(
                            child: Text(widget.title, style: Compact.heading)),
                        if (widget.create != null)
                          TextButton.icon(
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('新分类'),
                              onPressed: () async {
                                final path = await widget.create!();
                                if (path != null && context.mounted)
                                  Navigator.pop(context, path);
                              }),
                        IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: () => Navigator.pop(context))
                      ]),
                      Expanded(child: LayoutBuilder(builder: (c, box) {
                        final columns = (box.maxWidth /
                                MediaQuery.textScalerOf(c).scale(94))
                            .floor()
                            .clamp(1, 3);
                        final width =
                            (box.maxWidth - 8 * (columns - 1)) / columns;
                        return SingleChildScrollView(
                            padding: const EdgeInsets.only(top: 6, bottom: 16),
                            child: Column(children: [
                              for (final entry in groups.entries)
                                group(entry.key, entry.value, width)
                            ]));
                      }))
                    ])))));
  }
}
