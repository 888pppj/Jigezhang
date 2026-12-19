part of 'main.dart';

extension Actions on Screen {
  Future<bool> ask(String title, String message) async =>
      await showDialog<bool>(
          context: context,
          builder: (c) =>
              AlertDialog(title: Text(title), content: Text(message), actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c), child: const Text('取消')),
                FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('确认'))
              ])) ??
      false;
  Future<String?> prompt(String title, [String initial = '']) async {
    String value = initial;
    return showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
                title: Text(title),
                content: TextFormField(
                    initialValue: initial,
                    autofocus: true,
                    maxLength: 24,
                    onChanged: (s) => value = s),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('取消')),
                  FilledButton(
                      onPressed: () {
                        if (value.trim().isNotEmpty && !value.contains('|'))
                          Navigator.pop(c, value.trim());
                      },
                      child: const Text('保存'))
                ]));
  }

  Future<String?> pick(String title, List<String> choices) =>
      showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          useSafeArea: true,
          builder: (c) => SafeArea(
                  child: ListView(shrinkWrap: true, children: [
                ListTile(title: txt(title, 18, ink, true)),
                for (final s in choices)
                  ListTile(title: Text(s), onTap: () => Navigator.pop(c, s))
              ])));
  Future<void> chooseBook() async {
    final to = await pick('切换账本', [...books, '＋ 新建账本', '重命名当前账本']);
    if (to == null) return;
    if (to == '＋ 新建账本' || to == '重命名当前账本') {
      final rename = to.startsWith('重');
      if (rename && book == defaultBook) {
        tip('默认总账本保留原名');
        return;
      }
      final name = await prompt(to, rename ? book : '');
      if (name == null) return;
      if (books.contains(name) || name.length > 10 || name == to) {
        tip('账本重名或超过10个字');
        return;
      }
      final list = books;
      await db.transaction(() async {
        if (rename) {
          list.remove(book);
          await db.put(records.map((b) => Bill.read(b.json())..book = name));
        }
        await db.set('books', [...list, name]);
      });
      book = name;
    } else {
      book = to;
    }
    await db.set('current', book);
    await reload();
  }

  Future<bool> edit(Bill b, {bool existing = false}) async {
    String amount = b.value == 0 ? '' : money(b.value), warning = '';
    final key = keyOf(b.note);
    bool remember = false;
    final ok = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (ctx) => StatefulBuilder(
            builder: (c, update) => SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                    20, 0, 20, MediaQuery.viewInsetsOf(c).bottom + 28),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        txt(existing ? '编辑记录' : '确认记录', 19, ink, true),
                        const Spacer(),
                        if (existing)
                          IconButton(
                              onPressed: () async {
                                if (await ask('删除这笔记录？', '删除后可在底部提示中撤销。') &&
                                    ctx.mounted) {
                                  b.value = -1;
                                  Navigator.pop(ctx, true);
                                }
                              },
                              icon: const Icon(Icons.delete_outline,
                                  color: Colors.redAccent))
                      ]),
                      if (b.type != transfer)
                        SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(
                                  value: expense, label: Text(expense)),
                              ButtonSegment(value: income, label: Text(income))
                            ],
                            selected: {
                              b.type
                            },
                            onSelectionChanged: (v) =>
                                update(() => b.type = v.first)),
                      TextFormField(
                          initialValue: amount,
                          decoration: const InputDecoration(labelText: '金额（元）'),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (v) => amount = v),
                      TextFormField(
                          initialValue: b.note,
                          decoration: const InputDecoration(labelText: '备注'),
                          onChanged: (s) => b.note = s),
                      if (b.type != transfer)
                        ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(b.cat.isEmpty ? '选择分类' : b.label),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () async {
                              var s =
                                  await pick('分类', ['＋ 新分类', ...categories]);
                              if (s == '＋ 新分类') s = await prompt('分类，如 餐饮/咖啡');
                              if (s != null) {
                                final labels = s.split('/');
                                update(() {
                                  b.cat = labels.first;
                                  b.sub = labels.length > 1 ? labels.last : '';
                                });
                              }
                            }),
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                              '${day(b.time)}  ${b.time.toString().substring(11, 16)}'),
                          trailing: const Icon(Icons.edit_calendar_outlined),
                          onTap: () async {
                            final d = await showDatePicker(
                                context: c,
                                initialDate: b.time,
                                firstDate: DateTime(1900),
                                lastDate: DateTime(2200, 12, 31));
                            if (d == null || !c.mounted) return;
                            final t = await showTimePicker(
                                context: c,
                                initialTime: TimeOfDay.fromDateTime(b.time));
                            update(() => b.time = DateTime(
                                d.year,
                                d.month,
                                d.day,
                                t?.hour ?? b.time.hour,
                                t?.minute ?? b.time.minute,
                                b.time.second));
                          }),
                      if (key.isNotEmpty && b.type != transfer)
                        CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('记住「$key」的分类',
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            value: remember,
                            onChanged: (v) => update(() => remember = v!)),
                      ExpansionTile(title: const Text('更多信息'), children: [
                        for (final k in ['计入收支', '计入预算'])
                          SwitchListTile(
                              title: Text(k),
                              value: b.extra[k] != '否',
                              onChanged: (v) =>
                                  update(() => b.extra[k] = v ? '是' : '否')),
                        for (final k in fields.where((k) =>
                            !k.startsWith('计入') &&
                            (b.extra[k] ?? '').isNotEmpty))
                          ListTile(title: Text(k), subtitle: Text(b.extra[k]!))
                      ]),
                      if (warning.isNotEmpty) txt(warning, 14, Colors.red),
                      FilledButton(
                          onPressed: () {
                            try {
                              b.value = cents(amount);
                              b.validate();
                              Navigator.pop(ctx, true);
                            } on FormatException catch (e) {
                              update(() => warning = e.message);
                            }
                          },
                          child: const Text('保存'))
                    ]))));
    if (ok == true && remember && b.value > 0) {
      final rules = Map<String, String>.from(settings['rules'] ?? {});
      rules[key] = '${b.type}|${b.cat}/${b.sub}';
      await db.set('rules', rules);
      settings['rules'] = rules;
    }
    return ok == true;
  }

  Future<void> manual([Bill? orig]) => guard(() async {
        final b = orig == null
            ? Bill(time: DateTime.now(), book: book)
            : Bill.read(orig.json());
        if (!await edit(b, existing: orig != null)) return;
        if (b.value == -1) {
          await db.remove(b.id);
        } else {
          await db.put([b]);
          date = b.time;
        }
        await reload();
        tip(
            b.value == -1 ? '已删除' : '已保存',
            () => guard(() async {
                  if (orig == null) {
                    await db.remove(b.id);
                  } else {
                    await db.put([orig]);
                  }
                  await reload();
                }));
      });
  Future<bool> verify() async {
    auth = true;
    try {
      return await bridge.invokeMethod<bool>('unlock') == true;
    } finally {
      auth = false;
    }
  }

  Future<void> lock() async {
    final next = settings['lock'] != true;
    if (!await verify()) return;
    await bridge.invokeMethod('shield', next);
    await db.set('lock', next);
    await reload();
  }

  List<File> backups() => dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.jgz'))
      .toList()
    ..sort((a, b) => b.path.compareTo(a.path));
  Future<void> snapshot() async {
    final file = File('${dir.path}/${stamp()}.jgz');
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(await db.backup(), flush: true);
    Ledger.unpack(await temp.readAsBytes());
    await temp.rename(file.path);
    for (final old in backups().skip(7)) {
      await old.delete();
    }
  }

  Future<void> export(String ext) async {
    final bytes = ext == 'jgz'
        ? await db.backup()
        : await compute(exportRows, (all, ext == 'xlsx'));
    final saved = await bridge.invokeMethod<bool>(
        'save', {'name': '记个账-${day(DateTime.now())}.$ext', 'bytes': bytes});
    if (saved == true) tip('文件已保存，请妥善保管');
  }

  String summary(List<Bill> rows) =>
      '共 ${rows.length} 笔\n收入 ¥${fmt(total(rows, income))}\n支出 ¥${fmt(total(rows, expense))}';
  Future<void> restore([File? f]) async {
    final bytes = f == null
        ? await bridge.invokeMethod<Uint8List>('open')
        : await f.readAsBytes();
    if (bytes == null) return;
    final data = Ledger.unpack(bytes);
    if (!await ask('恢复所有账本？', '${summary(data.$1)}\n将替换当前记录和设置，操作前会自动备份。'))
      return;
    await snapshot();
    await db.restore(data);
    await reload();
    book = settings['current'] ?? defaultBook;
    hidden = settings['hidden'] == true;
    await reload();
    tip('已恢复');
  }

  Future<void> importFile() async {
    final bytes = await bridge.invokeMethod<Uint8List>('open');
    if (bytes == null) return;
    final incoming = await compute(parseFile, bytes);
    final old = all.map((b) => b.origin).toSet();
    final rows = incoming.where((b) => !old.contains(b.origin)).toList()
      ..sort((a, b) => a.time.compareTo(b.time));
    if (rows.isEmpty) {
      tip('全部记录已导入，没有新增');
      return;
    }
    if (!await ask('确认导入',
        '${day(rows.first.time)} 至 ${day(rows.last.time)}\n${summary(rows)}\n跳过重复 ${incoming.length - rows.length} 笔\n账本：${rows.map((b) => b.book).toSet().join("、")}'))
      return;
    await snapshot();
    final id = stamp();
    for (final b in rows) {
      b.batch = id;
    }
    await db.transaction(() async {
      await db.put(rows);
      await db.set('last', id);
      await db.set('current', rows.last.book);
    });
    book = rows.last.book;
    date = rows.last.time;
    await reload();
    refresh(() => tab = 0);
    tip('已导入 ${rows.length} 笔');
  }

  Future<void> manage() async {
    final list = categories;
    final name = await pick('分类管理', ['＋ 新分类', ...list]);
    if (name == null) return;
    if (name == '＋ 新分类') {
      final s = await prompt('一级分类/二级分类');
      if (s != null && !list.contains(s))
        await db.set('categories', [s, ...list]);
    } else {
      final op = await pick(name, ['置顶', '重命名', '合并到其他分类']);
      if (op == null) return;
      if (op == '置顶') {
        list.remove(name);
        await db.set('categories', [name, ...list]);
      } else {
        final to = op == '重命名'
            ? await prompt('新分类名称', name)
            : await pick('合并到', list.where((s) => s != name).toList());
        if (to == null || to == name || to.startsWith('/')) return;
        final changed = all
            .where((b) => b.label.replaceAll(' / ', '/') == name)
            .map((b) => Bill.read(b.json())
              ..cat = to.split('/').first
              ..sub = to.contains('/') ? to.split('/').last : '')
            .toList();
        if (!await ask(op, '所有账本共 ${changed.length} 笔将归为 $to')) return;
        await snapshot();
        final rules = Map<String, String>.from(settings['rules'] ?? {});
        rules.updateAll((k, v) =>
            v.split('|').last.replaceFirst(RegExp(r'/$'), '') == name
                ? '${v.split("|").first}|$to'
                : v);
        await db.transaction(() async {
          await db.put(changed);
          await db.set('categories', [to, ...list.where((s) => s != name)]);
          await db.set('rules', rules);
        });
      }
    }
    await reload();
  }

  Future<void> rulesPage() async {
    final rules = Map<String, String>.from(settings['rules'] ?? {});
    final choice = await pick(
        '个人规则', ['＋ 添加规则', ...rules.keys.map((k) => '$k → ${rules[k]}')]);
    if (choice == null) return;
    final key =
        choice == '＋ 添加规则' ? await prompt('关键词') : choice.split(' → ').first;
    if (key == null) return;
    final t = await pick(key, [expense, income, '删除规则']);
    if (t == null) return;
    if (t == '删除规则') {
      rules.remove(key);
    } else {
      final cat = await pick('分类', categories);
      if (cat == null) return;
      rules[key] = '$t|$cat';
    }
    await db.set('rules', rules);
    await reload();
  }

  Widget profile() {
    Widget link(IconData icon, String title, Future<void> Function() fn) =>
        ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            leading: Icon(icon, color: blue),
            title: Text(title),
            trailing: const Icon(Icons.chevron_right, color: gray),
            onTap: () => guard(fn));
    return ListView(padding: const EdgeInsets.all(16), children: [
      card(Column(children: [
        link(Icons.book_outlined, '账本管理', chooseBook),
        ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            leading: const Icon(Icons.system_update_outlined, color: blue),
            title: const Text('检查更新'),
            subtitle: const Text('当前版本 1.0.1 · 浏览器查看最新版',
                style: TextStyle(fontSize: 12, color: gray)),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => guard(() async {
                  if (await bridge.invokeMethod<bool>('openReleases') != true)
                    tip('未能打开下载页，请检查浏览器设置');
                })),
        link(Icons.category_outlined, '分类管理', manage),
        link(Icons.tune, '自动分类规则', rulesPage),
        link(Icons.lock_outline, settings['lock'] == true ? '关闭应用锁' : '启用应用锁',
            lock)
      ])),
      gap,
      card(Column(children: [
        link(Icons.file_open_outlined, '导入咔皮 Excel 或 CSV', importFile),
        if ((settings['last'] ?? '') != '')
          link(Icons.undo, '撤销最近一次导入', () async {
            final batch = settings['last'];
            if (await ask('撤销导入？',
                '删除该批次 ${all.where((b) => b.batch == batch).length} 笔记录，包含此后编辑过的记录。')) {
              await snapshot();
              await db.undoImport(batch);
              await reload();
              tip('已撤销');
            }
          }),
        link(Icons.ios_share, '导出所有账本', () async {
          final ext = await pick('导出明细', ['xlsx', 'csv']);
          if (ext != null) await export(ext);
        }),
        link(Icons.save_outlined, '另存完整备份', () => export('jgz')),
        link(Icons.restore, '从文件恢复', () => restore()),
        link(Icons.history, '本地备份（最近7份）', () async {
          final files = backups();
          final dates =
              files.map((f) => f.lastModifiedSync().toString()).toList();
          final choice = await pick('本地备份', ['立即备份', ...dates]);
          if (choice == '立即备份') {
            await snapshot();
            tip('本地备份完成');
          } else if (choice != null) {
            await restore(files[dates.indexOf(choice)]);
          }
        }),
      ])),
      gap,
      card(link(Icons.info_outline, '关于记个账 · 1.0.1', () async {
        final license = await rootBundle.loadString('LICENSE-BeeCount.txt');
        if (!mounted) return;
        showAboutDialog(
            context: context,
            applicationName: '记个账',
            applicationVersion: '1.0.1 · 本地版',
            applicationLegalese:
                '基于 BeeCount 4.1.1\n© 2024-2026 sunxiao (TNT-Likely)',
            children: [SelectableText(license)]);
      })),
      gap,
      txt('账单仅保存在这台手机。卸载前请另存完整备份，导出的文件未加密，请妥善保管。', 13, gray)
    ]);
  }
}
