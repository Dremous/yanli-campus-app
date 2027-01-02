import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../electricity/electricity_client.dart';
import '../electricity/electricity_models.dart';
import '../electricity/electricity_store.dart';

class ElectricityPage extends StatefulWidget {
  const ElectricityPage({
    super.key,
    this.demo = false,
    this.embedded = false,
    this.client,
  });

  final bool demo;
  final bool embedded;
  final ElectricityClient? client;

  @override
  State<ElectricityPage> createState() => _ElectricityPageState();
}

class _ElectricityPageState extends State<ElectricityPage>
    with WidgetsBindingObserver {
  late final ElectricityClient _client = widget.client ?? ElectricityClient();
  late final bool _ownsClient = widget.client == null;

  ElectricityBinding? _binding;
  List<ElectricityProject> _projects = const [];
  List<ElectricityRoom> _rooms = const [];
  List<ElectricityMeter> _meters = const [];
  String? _projectId;
  String _roomQuery = '';
  bool _loadingBinding = true;
  bool _bindingRestoreFailed = false;
  bool _loadingProjects = false;
  bool _searchingRooms = false;
  bool _bindingRoom = false;
  bool _unbinding = false;
  bool _loadingMeters = false;
  int _projectsRequestId = 0;
  int _roomsRequestId = 0;
  int _metersRequestId = 0;
  bool _sessionInvalid = false;
  String? _error;
  DateTime? _lastUpdated;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.demo) {
      _loadingBinding = false;
    } else {
      unawaited(_restoreBinding());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsClient) _client.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _binding != null &&
        !_loadingMeters &&
        !widget.demo) {
      unawaited(_loadMeters(silent: true));
    }
  }

  Future<void> _restoreBinding() async {
    try {
      final binding = await ElectricityStore.read();
      if (!mounted) return;
      if (binding == null) {
        setState(() {
          _loadingBinding = false;
          _bindingRestoreFailed = false;
        });
        await _loadProjects();
        return;
      }
      setState(() {
        _binding = binding;
        _loadingBinding = false;
        _bindingRestoreFailed = false;
        _error = null;
      });
      await _loadMeters();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingBinding = false;
        _bindingRestoreFailed = true;
        _error = '$e';
      });
    }
  }

  Future<void> _retrySetup() async {
    if (_bindingRestoreFailed) {
      setState(() {
        _loadingBinding = true;
        _bindingRestoreFailed = false;
        _error = null;
      });
      await _restoreBinding();
      return;
    }
    await _loadProjects();
  }

  Future<void> _loadProjects() async {
    if (widget.demo) return;
    final requestId = ++_projectsRequestId;
    setState(() {
      _loadingProjects = true;
      _error = null;
    });
    try {
      final projects = await _client.searchProjects();
      if (!mounted || requestId != _projectsRequestId) return;
      final currentProjectId = _projectId;
      final keepCurrent =
          currentProjectId != null &&
          projects.any((project) => project.id == currentProjectId);
      final nextProjectId = keepCurrent
          ? currentProjectId
          : (projects.isEmpty ? null : projects.first.id);
      final projectChanged = nextProjectId != _projectId;
      setState(() {
        _projects = projects;
        _projectId = nextProjectId;
        if (projectChanged) {
          _roomsRequestId++;
          _rooms = const [];
          _searchingRooms = false;
        }
        _loadingProjects = false;
      });
    } on ElectricityException catch (e) {
      if (!mounted || requestId != _projectsRequestId) return;
      setState(() {
        _error = e.message;
        _loadingProjects = false;
      });
    } catch (e) {
      if (!mounted || requestId != _projectsRequestId) return;
      setState(() {
        _error = '加载项目失败：$e';
        _loadingProjects = false;
      });
    }
  }

  Future<void> _searchRooms() async {
    final query = _roomQuery.trim();
    if (query.isEmpty) {
      setState(() => _error = '请输入宿舍号，例如 1#南-1-101');
      return;
    }
    if (_projectId == null || _projectId!.isEmpty) {
      setState(() => _error = '请先选择项目');
      return;
    }
    final requestId = ++_roomsRequestId;
    final projectId = _projectId!;
    setState(() {
      _searchingRooms = true;
      _error = null;
      _rooms = const [];
    });
    try {
      final rooms = await _client.searchRooms(
        roomNo: query,
        projectId: projectId,
      );
      if (!mounted || requestId != _roomsRequestId) return;
      setState(() {
        _rooms = rooms;
        _searchingRooms = false;
        if (rooms.isEmpty) _error = '没有找到这个宿舍，请核对宿舍号';
      });
    } on ElectricityException catch (e) {
      if (!mounted || requestId != _roomsRequestId) return;
      setState(() {
        _error = e.message;
        _searchingRooms = false;
      });
    } catch (e) {
      if (!mounted || requestId != _roomsRequestId) return;
      setState(() {
        _error = '查找宿舍失败：$e';
        _searchingRooms = false;
      });
    }
  }

  Future<void> _bindRoom(ElectricityRoom room) async {
    final generation = ElectricityStore.generation;
    setState(() {
      _bindingRoom = true;
      _error = null;
    });
    try {
      final token = await _client.createRoomToken(room);
      if (!mounted) return;
      if (generation != ElectricityStore.generation) {
        setState(() => _bindingRoom = false);
        return;
      }
      final binding = ElectricityBinding.fromRoom(room, token);
      final saved = await ElectricityStore.save(
        binding,
        expectedGeneration: generation,
      );
      if (!mounted) return;
      if (!saved) {
        setState(() => _bindingRoom = false);
        return;
      }
      setState(() {
        _roomsRequestId++;
        _metersRequestId++;
        _binding = binding;
        _bindingRoom = false;
        _rooms = const [];
        _searchingRooms = false;
        _meters = const [];
        _loadingMeters = false;
      });
      await _loadMeters();
    } on ElectricityException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _bindingRoom = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '保存电费绑定失败：$e';
        _bindingRoom = false;
      });
    }
  }

  Future<void> _loadMeters({bool silent = false}) async {
    final binding = _binding;
    if (binding == null || widget.demo) return;
    final requestId = ++_metersRequestId;
    if (!silent) {
      setState(() {
        _loadingMeters = true;
        _error = null;
        _sessionInvalid = false;
      });
    }
    try {
      final meters = await _client.loadMeters(binding.token);
      if (!mounted ||
          requestId != _metersRequestId ||
          _binding?.token != binding.token) {
        return;
      }
      setState(() {
        _meters = meters;
        _loadingMeters = false;
        _sessionInvalid = false;
        _error = null;
        _lastUpdated = DateTime.now();
      });
    } on ElectricityException catch (e) {
      if (!mounted ||
          requestId != _metersRequestId ||
          _binding?.token != binding.token) {
        return;
      }
      setState(() {
        _error = e.message;
        _loadingMeters = false;
        _sessionInvalid = e.sessionInvalid;
      });
    } catch (e) {
      if (!mounted ||
          requestId != _metersRequestId ||
          _binding?.token != binding.token) {
        return;
      }
      setState(() {
        _error = '读取电表失败：$e';
        _loadingMeters = false;
        _sessionInvalid = false;
      });
    }
  }

  Future<void> _unbind() async {
    if (_unbinding) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('更换宿舍'),
        content: const Text('将清除本机保存的电费绑定，之后可以重新选择宿舍。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('重新绑定'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted || _unbinding) return;
    setState(() => _unbinding = true);
    try {
      await ElectricityStore.clear();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _unbinding = false;
        _error = '清除电费绑定失败：$e';
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _unbinding = false;
      _roomsRequestId++;
      _metersRequestId++;
      _binding = null;
      _meters = const [];
      _loadingMeters = false;
      _rooms = const [];
      _searchingRooms = false;
      _error = null;
      _lastUpdated = null;
      _sessionInvalid = false;
    });
    await _loadProjects();
  }

  Future<void> _openRecharge(ElectricityMeter meter) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('充值 ${meter.title}'),
        content: const Text(
          '学校当前只配置了微信支付，官方页面需要在微信内完成充值。'
          '请复制官方缴费链接，在微信中打开后按页面提示操作。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('复制并打开微信'),
          ),
        ],
      ),
    );
    if (go != true) return;
    await Clipboard.setData(const ClipboardData(text: electricityOfficialUrl));
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse('weixin://'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // 未安装微信时保留已复制链接，用户可手动打开。
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          opened ? '官方缴费链接已复制，已打开微信；请在微信中粘贴并打开链接' : '官方缴费链接已复制，请手动打开微信并粘贴链接',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _copyOfficialPage() async {
    await Clipboard.setData(const ClipboardData(text: electricityOfficialUrl));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('官方缴费链接已复制，可在微信内打开')));
  }

  @override
  Widget build(BuildContext context) {
    final content = _loadingBinding
        ? const Center(child: CircularProgressIndicator())
        : widget.demo
        ? _buildDemo()
        : _binding == null
        ? _buildSetup()
        : _buildDashboard();

    if (widget.embedded) {
      return SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: content,
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: const Text('空调电费'),
        actions: [
          if (_binding != null)
            IconButton(
              tooltip: '刷新余额',
              onPressed: _loadingMeters ? null : () => _loadMeters(),
              icon: _loadingMeters
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
          if (_binding != null)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'unbind' && !_unbinding) unawaited(_unbind());
                if (value == 'official') unawaited(_copyOfficialPage());
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'unbind',
                  enabled: !_unbinding,
                  child: const Text('更换宿舍'),
                ),
                const PopupMenuItem(
                  value: 'official',
                  child: Text('复制官方缴费链接'),
                ),
              ],
            ),
        ],
      ),
      body: SafeArea(child: content),
    );
  }

  Widget _header(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '空调电费',
                  style: TextStyle(
                    fontSize: 20,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '宿舍水电余额与充值',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
          if (_binding != null)
            IconButton(
              tooltip: '刷新余额',
              onPressed: _loadingMeters ? null : () => _loadMeters(),
              icon: _loadingMeters
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
        ],
      ),
    );
  }

  Widget _buildDemo() {
    final scheme = Theme.of(context).colorScheme;
    final card = Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bolt_outlined, size: 42, color: scheme.primary),
            const SizedBox(height: 12),
            const Text(
              '演示模式暂不连接电费系统',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              '退出演示账号后，可在“电费”标签绑定宿舍并查询空调电费。',
              textAlign: TextAlign.center,
              style: TextStyle(
                height: 1.6,
                color: scheme.onSurface.withValues(alpha: 0.62),
              ),
            ),
          ],
        ),
      ),
    );

    if (widget.embedded) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          _header(context),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: card,
            ),
          ),
        ],
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: card,
        ),
      ),
    );
  }

  Widget _buildSetup() {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        widget.embedded ? 28 : 32,
      ),
      children: [
        if (widget.embedded) _header(context),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.bolt, color: scheme.primary),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        '绑定宿舍',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '电费系统按“项目 + 宿舍号”识别房间。选择你的宿舍后，余额和空调回路会显示在这里。',
                  style: TextStyle(
                    height: 1.65,
                    color: scheme.onSurface.withValues(alpha: 0.66),
                  ),
                ),
                const SizedBox(height: 16),
                if (_loadingProjects)
                  const LinearProgressIndicator()
                else if (_projects.isEmpty)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _error ?? '未加载到项目列表',
                          style: TextStyle(color: scheme.error),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          unawaited(_retrySetup());
                        },
                        child: const Text('重试'),
                      ),
                    ],
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: _projectId,
                    decoration: const InputDecoration(
                      labelText: '项目',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final project in _projects)
                        DropdownMenuItem(
                          value: project.id,
                          child: Text(project.name),
                        ),
                    ],
                    onChanged: (value) {
                      _roomsRequestId++;
                      setState(() {
                        _projectId = value;
                        _rooms = const [];
                        _searchingRooms = false;
                        _error = null;
                      });
                    },
                  ),
                const SizedBox(height: 14),
                TextField(
                  decoration: const InputDecoration(
                    labelText: '宿舍号',
                    hintText: '例如 1#南-1-101',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.search),
                  ),
                  textInputAction: TextInputAction.search,
                  onChanged: (value) => _roomQuery = value,
                  onSubmitted: (_) => _searchRooms(),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _searchingRooms ? null : _searchRooms,
                  icon: _searchingRooms
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.search),
                  label: Text(_searchingRooms ? '正在查找…' : '查找宿舍'),
                ),
              ],
            ),
          ),
        ),
        if (_error != null && _rooms.isNotEmpty) ...[
          const SizedBox(height: 12),
          _StatusCard(
            icon: Icons.info_outline,
            title: '提示',
            message: _error!,
            tone: _StatusTone.warning,
          ),
        ],
        if (_rooms.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            '找到 ${_rooms.length} 个结果',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < _rooms.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 64),
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: scheme.primary.withValues(alpha: 0.1),
                      child: Icon(
                        Icons.door_front_door_outlined,
                        color: scheme.primary,
                      ),
                    ),
                    title: Text(_rooms[i].displayName),
                    subtitle: Text(
                      _rooms[i].locationName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: _bindingRoom
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.chevron_right),
                    onTap: _bindingRoom ? null : () => _bindRoom(_rooms[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        _StatusCard(
          icon: Icons.security_outlined,
          title: '隐私与支付说明',
          message:
              '房间绑定令牌只保存在系统安全存储。学校当前只配置微信支付，需在微信内打开官方缴费页完成充值；'
              '应用不会保存银行卡或支付密码。',
          tone: _StatusTone.info,
        ),
      ],
    );
  }

  Widget _buildDashboard() {
    final scheme = Theme.of(context).colorScheme;
    final binding = _binding!;
    final meters = _meters;
    final total = meters.fold<double>(0, (sum, meter) => sum + meter.balance);
    return RefreshIndicator(
      onRefresh: () => _loadMeters(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          widget.embedded ? 28 : 32,
        ),
        children: [
          if (widget.embedded) _header(context),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.bolt, color: scheme.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          binding.roomNo,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          binding.locationName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurface.withValues(alpha: 0.58),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _unbinding ? null : _unbind,
                    child: const Text('更换宿舍'),
                  ),
                ],
              ),
            ),
          ),
          if (_sessionInvalid) ...[
            const SizedBox(height: 12),
            _StatusCard(
              icon: Icons.lock_outline,
              title: '绑定已失效',
              message: _error ?? '房间令牌已过期，请重新绑定宿舍。',
              tone: _StatusTone.error,
              action: TextButton(
                onPressed: _unbinding ? null : _unbind,
                child: const Text('重新绑定'),
              ),
            ),
          ] else if (_error != null) ...[
            const SizedBox(height: 12),
            _StatusCard(
              icon: Icons.cloud_off_outlined,
              title: '刷新失败',
              message: _error!,
              tone: _StatusTone.warning,
              action: TextButton(
                onPressed: _loadMeters,
                child: const Text('重试'),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          meters.length == 1 ? '当前余额' : '全部表余额',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurface.withValues(alpha: 0.58),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '¥ ${total.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 34,
                            height: 1.1,
                            fontWeight: FontWeight.w900,
                            color: total <= 0 ? scheme.error : scheme.primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _lastUpdated == null
                              ? '正在读取电表…'
                              : '更新于 ${_formatTime(_lastUpdated!)}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: scheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_loadingMeters)
                    const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Icon(
                      Icons.electric_meter_outlined,
                      color: scheme.primary.withValues(alpha: 0.5),
                      size: 38,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_loadingMeters && meters.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (meters.isEmpty)
            _StatusCard(
              icon: Icons.electric_meter_outlined,
              title: '没有查到电表',
              message: '该宿舍暂未返回电表数据，可能是尚未安装空调表，或学校侧数据未同步。',
              tone: _StatusTone.warning,
              action: TextButton(
                onPressed: _loadMeters,
                child: const Text('重新查询'),
              ),
            )
          else
            for (final meter in meters) ...[
              ElectricityMeterCard(
                meter: meter,
                paying: false,
                onRecharge: () => _openRecharge(meter),
              ),
              const SizedBox(height: 12),
            ],
          const SizedBox(height: 4),
          _StatusCard(
            icon: Icons.account_balance_wallet_outlined,
            title: '充值说明',
            message:
                '充值金额以元为单位，支付接口按分提交。到账可能有 5–15 分钟延迟，'
                '请支付完成后返回本页下拉刷新。学校当前只配置微信支付，需在微信内打开官方缴费页。',
            tone: _StatusTone.info,
            action: TextButton(
              onPressed: _copyOfficialPage,
              child: const Text('复制官方链接'),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime value) {
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.month)}-${two(local.day)} ${two(local.hour)}:${two(local.minute)}';
  }
}

enum _StatusTone { info, warning, error }

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.tone,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final _StatusTone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (tone) {
      _StatusTone.info => scheme.primary,
      _StatusTone.warning => const Color(0xFF9A6B00),
      _StatusTone.error => scheme.error,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontWeight: FontWeight.w700, color: color),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.55,
                      color: scheme.onSurface.withValues(alpha: 0.64),
                    ),
                  ),
                ],
              ),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

class ElectricityMeterCard extends StatelessWidget {
  const ElectricityMeterCard({
    super.key,
    required this.meter,
    required this.paying,
    required this.onRecharge,
  });

  final ElectricityMeter meter;
  final bool paying;
  final VoidCallback onRecharge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final statusColor = meter.normal ? scheme.primary : scheme.error;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  meter.isWater
                      ? Icons.water_drop_outlined
                      : Icons.air_outlined,
                  color: scheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    meter.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    meter.statusLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '¥ ${meter.balance.toStringAsFixed(2)}',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 30,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                  color: meter.balance <= 0 ? scheme.error : scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              '${meter.circuitSummary} · 今日 ${meter.dayUse.toStringAsFixed(2)} ${meter.unit}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: scheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '表号 ${meter.meterSn.isEmpty ? meter.meterId : meter.meterSn}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurface.withValues(alpha: 0.45),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 124,
                  child: FilledButton.tonalIcon(
                    onPressed: paying ? null : onRecharge,
                    icon: paying
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.account_balance_wallet_outlined),
                    label: Text(paying ? '处理中' : '充值'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
