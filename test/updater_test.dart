import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:jigezhang/updater.dart';

Map<String, dynamic> fixture() {
  const name = 'Jigezhang-v1.0.6-arm64.apk';
  return {
    'draft': false,
    'prerelease': false,
    'tag_name': 'v1.0.6',
    'body': '新版说明\n\n下载附件',
    'assets': [
      {
        'name': name,
        'state': 'uploaded',
        'size': 123,
        'digest': 'sha256:${'a' * 64}',
        'browser_download_url':
            'https://github.com/888pppj/Jigezhang/releases/download/v1.0.6/$name'
      }
    ]
  };
}

void main() {
  test('按数字比较正式版本，跳过旧版和当前版本', () {
    expect(newer('1.0.10', '1.0.9'), isTrue);
    expect(newer('1.1.0', '1.0.99'), isTrue);
    expect(UpdateRelease.parse(fixture(), installed: '1.0.6'), isNull);
    expect(UpdateRelease.parse(fixture(), installed: '2.0.0'), isNull);
    expect(UpdateRelease.parse(fixture(), installed: '1.0.5')!.notes, '新版说明');
  });
  test('拒绝草稿、预发布及不可信或不完整的附件', () {
    for (final flag in ['draft', 'prerelease']) {
      expect(
          () =>
              UpdateRelease.parse(fixture()..[flag] = true, installed: '1.0.5'),
          throwsFormatException);
    }
    for (final entry in {
      'digest': 'sha256:0',
      'size': 0,
      'browser_download_url': 'https://example.com/app.apk'
    }.entries) {
      final json = fixture();
      (json['assets'][0] as Map)[entry.key] = entry.value;
      expect(() => UpdateRelease.parse(json, installed: '1.0.5'),
          throwsFormatException);
    }
  });
  test('应用版本与简繁英资源一致', () {
    final locales = [
      for (final l in ['zh', 'zh_TW', 'en'])
        jsonDecode(File('lib/l10n/app_$l.arb').readAsStringSync()) as Map
    ];
    for (final locale in locales) {
      expect(locale.keys, unorderedEquals(locales.first.keys));
      expect(locale['versionHint'], contains(currentVersion));
    }
    expect(File('android/app/build.gradle').readAsStringSync(),
        contains("versionName '$currentVersion'"));
  });
}
