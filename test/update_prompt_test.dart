import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yanli_campus/core/app_theme.dart';
import 'package:yanli_campus/core/update_service.dart';
import 'package:yanli_campus/widgets/update_prompt.dart';

void main() {
  testWidgets('发现新版本时可前往对应安装包', (tester) async {
    final opened = <Uri>[];
    final service = UpdateService(
      platform: TargetPlatform.android,
      launch: (uri) async {
        opened.add(uri);
        return true;
      },
    );
    const check = UpdateCheck(
      currentVersion: '1.3.3',
      latestVersion: '1.3.4',
      release: AppRelease(
        tagName: 'v1.3.4',
        version: '1.3.4',
        htmlUrl: 'https://github.com/Dremous/yanli-campus-app/releases/tag/v1.3.4',
        body: '新增应用内更新检查。',
        publishedAt: null,
        assets: [
          ReleaseAsset(
            name: 'yanli-campus-1.3.4-android.apk',
            downloadUrl:
                'https://github.com/Dremous/yanli-campus-app/releases/download/v1.3.4/yanli-campus-1.3.4-android.apk',
            size: 100,
          ),
        ],
      ),
      asset: ReleaseAsset(
        name: 'yanli-campus-1.3.4-android.apk',
        downloadUrl:
            'https://github.com/Dremous/yanli-campus-app/releases/download/v1.3.4/yanli-campus-1.3.4-android.apk',
        size: 100,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showUpdateAvailableDialog(
                  context: context,
                  check: check,
                  service: service,
                ),
                child: const Text('打开更新'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开更新'));
    await tester.pumpAndSettle();
    expect(find.text('发现新版本 1.3.4'), findsOneWidget);
    expect(find.text('当前版本 1.3.3，已发布 v1.3.4。'), findsOneWidget);

    await tester.tap(find.text('前往下载'));
    await tester.pumpAndSettle();
    expect(opened, hasLength(1));
    expect(opened.single.toString(), contains('yanli-campus-1.3.4-android.apk'));
  });
}
