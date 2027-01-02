import 'package:material_ui/material_ui.dart';

import '../core/app_version.dart';
import '../core/term.dart';
import '../models/models.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({
    super.key,
    required this.profile,
    required this.username,
    required this.demo,
    required this.termStart,
    required this.onOpenProfile,
    required this.onCheckUpdate,
    this.checkingUpdate = false,
    this.updateMessage = '',
    required this.onTermStartChanged,
    required this.onClear,
    required this.onLogout,
  });

  final Profile profile;
  final String username;
  final bool demo;
  final String termStart;
  final VoidCallback onOpenProfile;
  final Future<void> Function() onCheckUpdate;
  final bool checkingUpdate;
  final String updateMessage;
  final Future<void> Function(DateTime date) onTermStartChanged;
  final Future<void> Function() onClear;
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '我的',
                  style: const TextStyle(
                    fontSize: 20,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: scheme.primary.withValues(
                            alpha: 0.12,
                          ),
                          child: Text(
                            (profile.xm.isNotEmpty ? profile.xm : profile.xh)
                                .characters
                                .first,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      profile.displayName,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (demo) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFF3D6),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: const Text(
                                        '演示',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: Color(0xFF9A6B00),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                demo
                                    ? '演示账号 · 不连接教务系统'
                                    : '学号 ${profile.xh}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: scheme.onSurface.withValues(
                                    alpha: 0.55,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.verified_user_outlined,
                          color: scheme.primary.withValues(alpha: 0.7),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                _SectionTitle(text: '账号'),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.person_search_outlined),
                    title: const Text('个人信息'),
                    subtitle: Text(
                      '姓名、学号、学期与本地数据状态',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onOpenProfile,
                  ),
                ),
                const SizedBox(height: 20),
                _SectionTitle(text: '教学设置'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.event_available_outlined),
                        title: const Text('开学第一周'),
                        subtitle: Text(
                          termStart.isEmpty ? '未设置，将按校历自动推算' : '$termStart（周一）',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurface.withValues(alpha: 0.55),
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _pickTermStart(context),
                      ),
                      if (!demo) ...[
                        Divider(
                          height: 1,
                          indent: 56,
                          color: scheme.outlineVariant.withValues(alpha: 0.35),
                        ),
                        ListTile(
                          leading: const Icon(Icons.cleaning_services_outlined),
                          title: const Text('清除本地数据'),
                          subtitle: Text(
                            '清除加密保存的学号、姓名、自动登录会话与本地缓存',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: scheme.onSurface.withValues(alpha: 0.55),
                            ),
                          ),
                          onTap: () => _confirmClear(context),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _SectionTitle(text: '关于'),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Theme(
                        data: Theme.of(context)
                            .copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          leading: const Icon(Icons.privacy_tip_outlined),
                          title: const Text('隐私说明'),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            20,
                            0,
                            20,
                            16,
                          ),
                          children: [
                            Text(
                              '1. 学号、密码只在本机使用，密码经教务系统公钥加密后提交，不保存明文。\n'
                              '2. 登录会话、学号、姓名加密保存在系统安全存储中；退出登录或清除本地数据会删除会话。\n'
                              '3. 课表、校历、成绩使用 AES-256-GCM 加密缓存在本机，只有点击刷新或切换学期时才重新拉取。\n'
                              '4. 数据仅在本机展示，不上传任何第三方服务器。\n'
                              '5. 本应用为非官方工具，请仅查询本人数据。',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.7,
                                color: scheme.onSurface.withValues(alpha: 0.62),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(
                        height: 1,
                        indent: 56,
                        color: scheme.outlineVariant.withValues(alpha: 0.35),
                      ),
                      const ListTile(
                        leading: Icon(Icons.info_outline),
                        title: Text('版本'),
                        trailing: Text(appVersion),
                      ),
                      Divider(
                        height: 1,
                        indent: 56,
                        color: scheme.outlineVariant.withValues(alpha: 0.35),
                      ),
                      ListTile(
                        leading: const Icon(Icons.system_update_alt),
                        title: const Text('检查更新'),
                        subtitle: Text(
                          checkingUpdate
                              ? '正在检查 GitHub 最新 Release…'
                              : (updateMessage.isNotEmpty
                                  ? updateMessage
                                  : '自动检测 GitHub 最新 Release'),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurface.withValues(alpha: 0.55),
                          ),
                        ),
                        trailing: checkingUpdate
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.chevron_right),
                        onTap: checkingUpdate ? null : () => onCheckUpdate(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: () => _confirmLogout(context),
                  icon: const Icon(Icons.logout),
                  label: const Text('退出登录'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.error,
                    side: BorderSide(
                      color: scheme.error.withValues(alpha: 0.45),
                    ),
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  '烟理校园 · 烟台理工学院\n非官方学生工具',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.6,
                    color: scheme.onSurface.withValues(alpha: 0.4),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickTermStart(BuildContext context) async {
    final initial = parseDate(termStart) ?? mondayOf(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030, 12, 31),
      helpText: '选择开学第一周（自动取该周周一）',
      cancelText: '取消',
      confirmText: '保存',
    );
    if (picked == null) return;
    final monday = mondayOf(picked);
    await onTermStartChanged(monday);
  }

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清除本地数据'),
        content: const Text('将删除加密保存的学号姓名、自动登录会话和本地缓存，不影响教务系统里的任何数据。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('清除'),
          ),
        ],
      ),
    );
    if (ok == true) await onClear();
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出登录'),
        content: const Text('将关闭当前会话并返回登录页。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (ok == true) await onLogout();
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurface
              .withValues(alpha: 0.55),
        ),
      ),
    );
  }
}
