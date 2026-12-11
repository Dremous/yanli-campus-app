import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yanli_campus/core/update_service.dart';

void main() {
  group('版本比较', () {
    test('识别 v 前缀、构建号与预发布后缀', () {
      expect(compareVersions('v1.3.4', '1.3.3'), 1);
      expect(compareVersions('1.3.3+7', '1.3.3'), 0);
      expect(compareVersions('1.3.4-beta.1', '1.3.3'), 1);
      expect(compareVersions('1.2.10', '1.2.9'), 1);
      expect(normalizeVersion('v1.3.4+8'), '1.3.4');
    });
  });

  group('GitHub Release 解析', () {
    final release = AppRelease.fromJson({
      'tag_name': 'v1.3.4',
      'html_url': 'https://github.com/Dremous/yanli-campus-app/releases/tag/v1.3.4',
      'body': '## 烟理校园 1.3.4\n\n- 版本：`1.3.4`\n\n新增应用内更新检查。',
      'published_at': '2026-11-30T10:00:00Z',
      'assets': [
        {
          'name': 'yanli-campus-1.3.4-android.apk',
          'browser_download_url': 'https://example.com/android.apk',
          'size': 100,
        },
        {
          'name': 'yanli-campus-1.3.4-windows-x64.zip',
          'browser_download_url': 'https://example.com/windows.zip',
          'size': 200,
        },
        {
          'name': 'yanli-campus-1.3.4-linux-x64.zip',
          'browser_download_url': 'https://example.com/linux.zip',
          'size': 300,
        },
      ],
    });

    test('读取版本、页面与产物', () {
      expect(release.version, '1.3.4');
      expect(release.htmlUrl, contains('/v1.3.4'));
      expect(release.assets, hasLength(3));
      expect(release.assets.first.size, 100);
    });

    test('按平台选择安装包', () {
      expect(
        selectReleaseAsset(release, TargetPlatform.android)?.name,
        'yanli-campus-1.3.4-android.apk',
      );
      expect(
        selectReleaseAsset(release, TargetPlatform.windows)?.name,
        'yanli-campus-1.3.4-windows-x64.zip',
      );
      expect(
        selectReleaseAsset(release, TargetPlatform.linux)?.name,
        'yanli-campus-1.3.4-linux-x64.zip',
      );
      expect(selectReleaseAsset(release, TargetPlatform.iOS), isNull);
    });

    test('Release 说明去掉 Markdown 标记并截断', () {
      final summary = summarizeReleaseNotes(
        '## 标题\n\n| 表格 |\n| --- |\n- 版本：`1.3.4`\n新增**应用内**更新。',
        maxLength: 20,
      );
      expect(summary, contains('新增应用内更新'));
      expect(summary, isNot(contains('##')));
      expect(summary, isNot(contains('|')));
    });

    test('优先使用 jsDelivr 加速下载地址', () {
      final accelerated = AppRelease.fromJson({
        'tag_name': 'v1.3.7',
        'html_url':
            'https://github.com/Dremous/yanli-campus-app/releases/tag/v1.3.7',
        'assets': [
          {
            'name': 'yanli-campus-1.3.7-android.apk',
            'browser_download_url': 'https://github.com/example/android.apk',
            'cdn_url':
                'https://cdn.jsdelivr.net/gh/Dremous/yanli-campus-app@cdn/yanli-campus-1.3.7-android.apk',
            'size': 300,
          },
        ],
      });
      expect(
        accelerated.assets.single.downloadUrl,
        startsWith('https://cdn.jsdelivr.net/gh/Dremous/yanli-campus-app@cdn/'),
      );
    });
  });
}
