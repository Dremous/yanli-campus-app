import 'package:material_ui/material_ui.dart';

import '../core/update_service.dart';

Future<void> showUpdateAvailableDialog({
  required BuildContext context,
  required UpdateCheck check,
  required UpdateService service,
}) async {
  final notes = summarizeReleaseNotes(check.release.body);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return AlertDialog(
        title: Text('发现新版本 ${check.latestVersion}'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430, maxHeight: 420),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '当前版本 ${check.currentVersion}，GitHub 已发布 ${check.release.tagName}。',
                  style: const TextStyle(fontSize: 13.5, height: 1.6),
                ),
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.55,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      notes,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.65,
                        color: scheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  check.asset == null
                      ? '当前平台未找到单独安装包，将打开 GitHub Release 页面。'
                      : '安装包：${check.asset!.name}',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.5,
                    color: scheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('稍后'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(check.asset == null ? '查看 Release' : '前往下载'),
          ),
        ],
      );
    },
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await service.openDownload(check);
  } on UpdateException catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error.message)));
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('无法打开下载链接')));
  }
}
