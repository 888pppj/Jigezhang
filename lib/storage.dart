import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'ledger.dart';

class Ledger extends GeneratedDatabase {
  Ledger(File file) : super(NativeDatabase.createInBackground(file));
  @override
  int get schemaVersion => 1;
  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];
  @override
  MigrationStrategy get migration => MigrationStrategy(onCreate: (db) async {
        await customStatement(
            'CREATE TABLE bills(id TEXT PRIMARY KEY, book TEXT, stamp TEXT, origin TEXT, batch TEXT, body TEXT NOT NULL)');
        await customStatement(
            "CREATE UNIQUE INDEX sources ON bills(origin) WHERE origin<>''");
        await customStatement(
            'CREATE INDEX ledger_time ON bills(book, stamp DESC)');
        await customStatement('CREATE TABLE prefs(k TEXT PRIMARY KEY, v TEXT)');
      });
  Future<List<Bill>> read() async => (await customSelect(
              'SELECT body FROM bills ORDER BY stamp DESC,rowid DESC')
          .get())
      .map((r) => Bill.read(jsonDecode(r.read<String>('body'))))
      .toList();
  Future<Json> prefs() async => {
        for (final r in await customSelect('SELECT * FROM prefs').get())
          r.read<String>('k'): jsonDecode(r.read<String>('v'))
      };
  Future<void> set(String name, dynamic v) => customStatement(
      'INSERT OR REPLACE INTO prefs VALUES(?,?)', [name, jsonEncode(v)]);
  Future<void> put(Iterable<Bill> rows) async {
    if (rows.isEmpty) return;
    await batch((q) {
      var i = 0;
      final epoch = DateTime.now().microsecondsSinceEpoch;
      for (final b in rows) {
        b.validate();
        if (b.id.isEmpty) b.id = '$epoch-${i++}';
        q.customStatement('INSERT OR REPLACE INTO bills VALUES(?,?,?,?,?,?)', [
          b.id,
          b.book,
          b.time.toIso8601String(),
          b.origin,
          b.batch,
          jsonEncode(b.json())
        ]);
      }
    });
  }

  Future<void> remove(String id) =>
      customStatement('DELETE FROM bills WHERE id=?', [id]);
  Future<void> undoImport(String batch) => transaction(() async {
        if (batch.isEmpty) return;
        await customStatement('DELETE FROM bills WHERE batch=?', [batch]);
        await set('last', '');
      });
  Future<Uint8List> backup() async {
    final body = {
      'version': 1,
      'rows': (await read()).map((b) => b.json()).toList(),
      'prefs': await prefs()
        ..remove('lock')
    };
    return Uint8List.fromList(
        utf8.encode(jsonEncode({'data': body, 'sha256': hash(body)})));
  }

  static (List<Bill>, Json) unpack(List<int> bytes) {
    final wrapper = jsonDecode(utf8.decode(bytes));
    final j = wrapper['data'];
    if (wrapper['sha256'] != hash(j) || j['version'] != 1)
      throw const FormatException('备份校验失败');
    final list = [for (final r in j['rows']) Bill.read(r)..validate()];
    if (list.map((b) => b.id).toSet().length != list.length ||
        list.any((b) => b.id.isEmpty) ||
        list
                .where((b) => b.origin.isNotEmpty)
                .map((b) => b.origin)
                .toSet()
                .length !=
            list.where((b) => b.origin.isNotEmpty).length)
      throw const FormatException('重复记录');
    final prefs = j['prefs'] as Json;
    for (final k in ['books', 'categories']) {
      if (prefs[k] != null) List<String>.from(prefs[k]);
    }
    if (prefs['rules'] != null) Map<String, String>.from(prefs['rules']);
    return (list, prefs);
  }

  Future<void> restore((List<Bill>, Json) data) => transaction(() async {
        await customStatement('DELETE FROM bills');
        await customStatement("DELETE FROM prefs WHERE k<>'lock'");
        await put(data.$1);
        for (final p in data.$2.entries) {
          if (p.key != 'lock') await set(p.key, p.value);
        }
      });
}
