import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

const currentVersion = '1.0.6';
const repository = '888pppj/Jigezhang';

bool newer(String candidate, String installed) {
  final pattern = RegExp(r'^\d{1,6}\.\d{1,6}\.\d{1,6}$');
  if (!pattern.hasMatch(candidate) || !pattern.hasMatch(installed))
    throw const FormatException();
  final a = candidate.split('.').map(int.parse).toList(),
      b = installed.split('.').map(int.parse).toList();
  for (int i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

class UpdateRelease {
  final String version, notes, digest;
  final int size;
  final Uri url;
  UpdateRelease._(this.version, this.notes, this.digest, this.size, this.url);
  static UpdateRelease? parse(Map<String, dynamic> json,
      {String installed = currentVersion}) {
    final tag = json['tag_name'] as String;
    if (json['draft'] != false ||
        json['prerelease'] != false ||
        !tag.startsWith('v')) throw const FormatException();
    final version = tag.substring(1);
    if (!newer(version, installed)) return null;
    final name = 'Jigezhang-$tag-arm64.apk';
    final asset = (json['assets'] as List)
        .singleWhere((a) => a['name'] == name && a['state'] == 'uploaded');
    final url =
        Uri.https('github.com', '/$repository/releases/download/$tag/$name');
    final size = asset['size'] as int;
    final hash = asset['digest'] as String;
    if (asset['browser_download_url'] != url.toString() ||
        size <= 0 ||
        size > 128 * 1024 * 1024 ||
        !RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(hash))
      throw const FormatException();
    final notes = (json['body'] as String? ?? '')
        .split('\n\n下载')
        .first
        .split('\n\nSHA-256')
        .first
        .trim();
    return UpdateRelease._(version, notes, hash.substring(7), size, url);
  }
}

class UpdateClient {
  HttpClient? _active;
  void cancel() => _active?.close(force: true);

  Future<T> _request<T>(Uri uri, Duration limit,
      Future<T> Function(HttpClientResponse) read) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..userAgent = 'Jigezhang/$currentVersion';
    _active = client;
    Future<T> run() async {
      for (int i = 0; i < 5; i++) {
        if (uri.scheme != 'https' ||
            uri.port != 443 ||
            uri.userInfo.isNotEmpty ||
            !{
              'api.github.com',
              'github.com',
              'release-assets.githubusercontent.com',
              'objects.githubusercontent.com'
            }.contains(uri.host)) throw const FormatException();
        final req = await client.getUrl(uri);
        req.followRedirects = false;
        final res = await req.close();
        if (res.isRedirect) {
          uri = uri.resolve(res.headers.value('location')!);
          await res.drain<void>();
          continue;
        }
        if (res.statusCode != 200) throw const HttpException('HTTP');
        return read(res);
      }
      throw const FormatException();
    }

    try {
      return await run().timeout(limit);
    } finally {
      client.close(force: true);
      if (identical(_active, client)) _active = null;
    }
  }

  Future<UpdateRelease?> latest({String installed = currentVersion}) =>
      _request(
          Uri.https('api.github.com', '/repos/$repository/releases/latest'),
          const Duration(seconds: 18), (response) async {
        final bytes = <int>[];
        await for (final chunk in response) {
          if (bytes.length + chunk.length > 1024 * 1024)
            throw const FormatException();
          bytes.addAll(chunk);
        }
        return UpdateRelease.parse(jsonDecode(utf8.decode(bytes)),
            installed: installed);
      });

  Future<void> download(
      UpdateRelease release, Directory dir, void Function(int) progress) async {
    final folder =
        await Directory('${dir.path}/updates').create(recursive: true);
    final apk = File('${folder.path}/${release.digest}.apk');
    if (await apk.exists() &&
        await apk.length() == release.size &&
        (await sha256.bind(apk.openRead()).first).toString() ==
            release.digest) {
      progress(100);
      return;
    }
    final temp =
        await File('${apk.path}.${DateTime.now().microsecondsSinceEpoch}.part')
            .create(exclusive: true);
    try {
      await _request(release.url, const Duration(minutes: 5), (res) async {
        int received = 0, percent = -1;
        final out = temp.openWrite();
        try {
          await out
              .addStream(res.timeout(const Duration(seconds: 25)).map((chunk) {
            received += chunk.length;
            if (received > release.size) throw const FormatException();
            final next = received * 100 ~/ release.size;
            if (next != percent) progress(percent = next);
            return chunk;
          }));
        } finally {
          await out.close();
        }
        if (received != release.size) throw const FormatException();
      });
      if ((await sha256.bind(temp.openRead()).first).toString() !=
          release.digest) throw const FormatException();
      await temp.rename(apk.path);
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }
}
