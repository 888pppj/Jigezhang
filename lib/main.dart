import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'ledger.dart';
import 'storage.dart';
import 'files.dart';
import 'upstream/month_range.dart';
part 'pages.dart';
part 'actions.dart';

const blue = Color(0xff2860f5),
    orange = Color(0xffff8514),
    green = Color(0xff18af8b),
    ink = Color(0xff232428),
    gray = Color(0xff888991),
    bg = Color(0xfff6f6f7);
const bridge = MethodChannel('personal');
const gap = SizedBox(height: 16);
Widget txt(String s,
        [double size = 15, Color color = ink, bool bold = false]) =>
    Text(s,
        style: TextStyle(
            fontSize: size,
            color: color,
            fontWeight: bold ? FontWeight.w600 : FontWeight.w400));
Widget card(Widget child, {double p = 13}) => Container(
    padding: EdgeInsets.all(p),
    decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(16)),
    child: child);
String emoji(String s) {
  for (final e in {
    '咖啡': '☕',
    '奶茶': '🧋',
    '快餐': '🍔',
    '生活用品': '🧻',
    '生活费': '🛍️',
    '餐饮': '🍜',
    '交通': '🚕',
    '购物': '🛒',
    '休闲': '🏀',
    '收入': '💰',
    '住房': '🏠',
    '工资': '💰',
    '转账': '🔄',
    '学习': '📚',
    '医疗': '💊',
    '旅行': '🧳'
  }.entries) {
    if (s.contains(e.key)) return e.value;
  }
  return '🧾';
}

String stamp() => DateTime.now().microsecondsSinceEpoch.toString();
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Personal());
}

class Personal extends StatelessWidget {
  const Personal({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
      title: '记个账',
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [
        Locale('zh', 'CN'),
        Locale('zh', 'TW'),
        Locale('en')
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
              seedColor: blue, primary: blue, surface: Colors.white),
          scaffoldBackgroundColor: bg,
          iconButtonTheme: const IconButtonThemeData(
              style: ButtonStyle(iconSize: WidgetStatePropertyAll(20))),
          navigationBarTheme: const NavigationBarThemeData(
              iconTheme: WidgetStatePropertyAll(IconThemeData(size: 21))),
          listTileTheme: const ListTileThemeData(
              titleTextStyle: TextStyle(fontSize: 14, color: ink),
              iconColor: gray),
          appBarTheme: const AppBarTheme(
              backgroundColor: bg, surfaceTintColor: Colors.transparent),
          dividerColor: bg,
          dialogTheme: const DialogTheme(backgroundColor: Colors.white)),
      home: const Home());
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => Screen();
}

class Screen extends State<Home> with WidgetsBindingObserver {
  void refresh(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  late Directory dir;
  late Ledger db;
  var all = <Bill>[];
  Json settings = {};
  String book = defaultBook;
  bool busy = false,
      hidden = false,
      ready = false,
      locked = false,
      auth = false,
      opened = false;
  String error = '';
  int tab = 0, period = 1;
  DateTime date = DateTime.now();
  DateTimeRange? custom;
  String statType = expense;
  final input = TextEditingController();
  LocalTextParser parser = LocalTextParser([], {});
  List<String> get books => {
        defaultBook,
        ...List<String>.from(settings['books'] ?? []),
        ...all.map((b) => b.book)
      }.toList();
  List<Bill> get records => all.where((b) => b.book == book).toList();
  List<String> get categories => {
        ...List<String>.from(settings['categories'] ?? []),
        ...records.map((b) => b.label.replaceAll(' / ', '/')),
        ...defaults.values
      }.where((s) => s != transfer).toList();
  String fmt(int n) => hidden
      ? '••••'
      : money(n)
          .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+\.)'), (m) => '${m[1]},');
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    input.dispose();
    if (opened) db.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && settings['lock'] == true && !auth)
      setState(() => locked = true);
  }

  Future<void> start() async {
    try {
      dir = Directory((await bridge.invokeMethod<String>('dir'))!);
      db = Ledger(File('${dir.path}/ledger.db'));
      opened = true;
      settings = await db.prefs();
      locked = settings['lock'] == true;
      await bridge.invokeMethod('shield', locked);
      book = settings['current'] ?? defaultBook;
      hidden = settings['hidden'] == true;
      await reload();
      setState(() => ready = true);
      if (all.isNotEmpty &&
          (backups().isEmpty ||
              day(backups().first.lastModifiedSync()) != day(DateTime.now()))) {
        await guard(snapshot);
      }
    } catch (e) {
      setState(() => error = '账本打开失败，请重启应用。请勿卸载或清除数据。');
    }
  }

  Future<void> reload() async {
    all = await db.read();
    settings = await db.prefs();
    if (!books.contains(book)) book = defaultBook;
    parser = LocalTextParser(
        records, Map<String, String>.from(settings['rules'] ?? {}));
    if (mounted) setState(() {});
  }

  void tip(String s, [VoidCallback? undo]) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
          content: Text(s),
          behavior: SnackBarBehavior.floating,
          action: undo == null
              ? null
              : SnackBarAction(label: '撤销', onPressed: undo)));
  }

  Future<void> guard(Future<void> Function() work) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await work();
    } catch (e) {
      if (mounted)
        tip(e is FormatException
            ? e.message
            : e is PlatformException
                ? e.message ?? '系统操作未完成'
                : '操作失败，请检查文件格式或剩余空间');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() => guard(() async {
        final s = input.text.trim();
        if (s.isEmpty) return;
        final rows = parser.parse(s, DateTime.now(), book);
        if (rows.length > 20) throw const FormatException("请分批输入");
        if (rows.length > 1 || rows.any((b) => b.value == 0 || b.cat.isEmpty)) {
          for (final b in rows) {
            if (!await edit(b)) return;
          }
        }
        for (final b in rows) {
          b.validate();
        }
        await db.put(rows);
        if (input.text.trim() == s) input.clear();
        date = rows.first.time;
        await reload();
        tip(
            '已记 ${rows.length} 笔 · ${rows.first.name}',
            () => guard(() async {
                  await db.transaction(() async {
                    for (final b in rows) {
                      await db.remove(b.id);
                    }
                  });
                  await reload();
                }));
      });
  Widget composer() {
    final s = input.text.trim();
    final preview = s.isEmpty ? null : parser.parse(s, DateTime.now(), book);
    final b = preview?.first;
    return Container(
        margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        padding: const EdgeInsets.fromLTRB(16, 0, 2, 0),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x10000000),
                  blurRadius: 14,
                  offset: Offset(0, 3))
            ]),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (b != null)
                txt(
                    preview!.length > 1
                        ? '识别到 ${preview.length} 笔，逐笔确认'
                        : b.value == 0 || b.cat.isEmpty
                            ? '回车补充金额或分类'
                            : '${day(b.time)} · ${b.label} · ${b.type} ¥${fmt(b.value)}',
                    12,
                    blue),
              Row(children: [
                Expanded(
                    child: TextField(
                        controller: input,
                        style: const TextStyle(fontSize: 14),
                        maxLength: 180,
                        enabled: !busy,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => submit(),
                        textInputAction: TextInputAction.send,
                        decoration: const InputDecoration(
                            counterText: '',
                            hintStyle: TextStyle(color: gray, fontSize: 14),
                            hintText: '记一笔，例如 咖啡9元',
                            border: InputBorder.none))),
                IconButton.filled(
                    style: IconButton.styleFrom(
                        minimumSize: const Size.square(34),
                        iconSize: 19,
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.padded),
                    onPressed:
                        busy ? null : () => s.isEmpty ? manual() : submit(),
                    icon: Icon(s.isEmpty ? Icons.add : Icons.arrow_upward))
              ])
            ]));
  }

  @override
  Widget build(BuildContext context) {
    if (!ready)
      return Scaffold(
          body: Center(child: txt(error.isEmpty ? '正在打开本地账本…' : error)));
    if (locked)
      return Scaffold(
          body: Center(
              child: FilledButton(
                  onPressed: () => guard(() async {
                        if (await verify()) setState(() => locked = false);
                      }),
                  child: const Text('解锁记个账'))));
    return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
            body: Container(
                decoration: BoxDecoration(
                    gradient: tab == 1
                        ? const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xffeaf3ff), bg],
                            stops: [0, .55])
                        : null),
                child: SafeArea(
                    bottom: false,
                    child: Column(children: [
                      Padding(
                          padding: const EdgeInsets.fromLTRB(6, 4, 16, 2),
                          child: Row(children: [
                            if (tab == 1)
                              IconButton(
                                  icon: const Icon(Icons.arrow_back),
                                  onPressed: () => setState(() => tab = 0)),
                            if (tab == 0)
                              IconButton(
                                  onPressed: () => setState(() => tab = 2),
                                  icon: const Icon(Icons.menu, color: gray)),
                            Expanded(
                                child: txt(['记个账', '收支统计', '我的'][tab], 19,
                                    tab == 1 ? blue : ink, true)),
                            ConstrainedBox(
                                constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.sizeOf(context).width * .43),
                                child: TextButton.icon(
                                    onPressed: () => guard(chooseBook),
                                    style: TextButton.styleFrom(
                                        textStyle:
                                            const TextStyle(fontSize: 13),
                                        minimumSize: const Size(60, 32),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10),
                                        backgroundColor: Colors.white),
                                    label: Text(book,
                                        overflow: TextOverflow.ellipsis),
                                    icon: const Icon(Icons.expand_more)))
                          ])),
                      if (busy) const LinearProgressIndicator(minHeight: 2),
                      Expanded(
                          child: tab == 0
                              ? home()
                              : tab == 1
                                  ? stats()
                                  : profile()),
                      if (tab == 0) composer(),
                    ]))),
            bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
                ? null
                : SafeArea(
                    child: NavigationBar(
                        backgroundColor: bg,
                        indicatorColor: Colors.white,
                        height: 54,
                        selectedIndex: tab,
                        labelBehavior:
                            NavigationDestinationLabelBehavior.alwaysHide,
                        onDestinationSelected: (i) {
                          FocusScope.of(context).unfocus();
                          setState(() {
                            tab = i;
                            if (i == 1) period = 1;
                          });
                        },
                        destinations: const [
                        NavigationDestination(
                            icon: Icon(Icons.home_outlined), label: '记录'),
                        NavigationDestination(
                            icon: Icon(Icons.donut_large), label: '统计'),
                        NavigationDestination(
                            icon: Icon(Icons.face_outlined), label: '我的')
                      ]))));
  }
}
