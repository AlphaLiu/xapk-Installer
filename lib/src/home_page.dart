import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'models.dart';
import 'theme.dart';

enum Phase { idle, importing, inspected, installing }

class LogLine {
  final String phase;
  final String message;
  LogLine(this.phase, this.message);
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final engine = XapkEngine();

  Phase _phase = Phase.idle;
  Inspection? _inspection;
  Map<String, dynamic> _device = {};
  bool _installAllowed = true;
  bool _storageAllowed = true;
  bool _withObbs = true;
  bool _busy = false;

  String _phaseLabel = '';
  double _percent = 0;
  String _message = '';
  final List<LogLine> _logs = [];
  final ScrollController _logScroll = ScrollController();

  String? _resultStatus;
  String? _resultMessage;
  String? _resultPackage;
  bool _confirmBlocked = false;

  StreamSubscription<Map<String, dynamic>>? _sub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sub = engine.events.listen(_onEvent);
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    _logScroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
      _pullResult();
    }
  }

  Future<void> _bootstrap() async {
    _device = await engine.deviceInfo();
    await _refreshPermissions();
    await _pullResult();
    if (mounted) setState(() {});
  }

  Future<void> _refreshPermissions() async {
    try {
      final p = await engine.permissions();
      if (!mounted) return;
      setState(() {
        _installAllowed = p['installAllowed'] == true;
        _storageAllowed = p['storageAllowed'] == true;
      });
    } catch (_) {}
  }

  Future<void> _pullResult() async {
    try {
      final r = await engine.lastResult();
      if (r == null || !mounted) return;
      setState(() {
        _resultStatus = r['status'] as String?;
        _resultMessage = r['message'] as String?;
        _resultPackage = r['package'] as String?;
        if (_resultStatus == 'success') {
          _phase = Phase.inspected;
        }
      });
      await _refreshInstalled();
    } catch (_) {}
  }

  Future<void> _refreshInstalled() async {
    final ins = _inspection;
    if (ins?.packageName == null) return;
    final info = await engine.installedInfo(ins!.packageName);
    if (!mounted) return;
    setState(() {
      _inspection = Inspection(
        displayName: ins.displayName,
        packageName: ins.packageName,
        versionName: ins.versionName,
        versionCode: ins.versionCode,
        minSdk: ins.minSdk,
        icon: ins.icon,
        splits: ins.splits,
        obbs: ins.obbs,
        installed: info['installed'] == true,
        installedVersionName: info['versionName'] as String?,
        installedVersionCode: (info['versionCode'] as num?)?.toInt(),
        failure: null,
      );
    });
  }

  void _onEvent(Map<String, dynamic> e) {
    final type = e['type'];
    if (type == 'progress') {
      final phase = e['phase'] as String? ?? '';
      final pct = (e['percent'] as num?)?.toDouble() ?? 0;
      final msg = e['message'] as String? ?? '';
      if (!mounted) return;
      setState(() {
        _message = msg;
        if (phase == 'import') {
          _phaseLabel = '导入文件';
          _percent = pct.clamp(0, 100) / 100;
        } else if (phase == 'extract') {
          _phase = Phase.installing;
          _phaseLabel = '解包 split APK';
          _percent = pct.clamp(0, 100) / 100;
        } else if (phase == 'session') {
          _phase = Phase.installing;
          _phaseLabel = '写入安装会话';
          _percent = pct.clamp(0, 100) / 100;
        } else if (phase == 'obbs') {
          _phaseLabel = '写入 OBB';
          _percent = pct.clamp(0, 100) / 100;
        }
      });
    } else if (type == 'log') {
      final msg = e['message'] as String? ?? '';
      if (msg.trim().isEmpty) return;
      setState(() => _logs.add(LogLine(e['phase'] as String? ?? 'info', msg)));
      _scrollLogs();
    } else if (type == 'confirm') {
      final blocked = e['blocked'] == true;
      if (!mounted) return;
      setState(() => _confirmBlocked = blocked);
      if (blocked) {
        // 广播拉起被 ROM 拦截：稍后用前台 Activity 再拉一次
        Future<void>.delayed(const Duration(milliseconds: 700), () async {
          final ok = await engine.retryConfirm();
          if (!mounted) return;
          if (ok) {
            setState(() => _confirmBlocked = false);
            _toast('已重新弹出系统安装确认');
          }
        });
      }
    } else if (type == 'result') {
      final status = e['status'] as String?;
      final msg = e['message'] as String?;
      final pkg = e['package'] as String?;
      engine.keepScreen(false);
      if (!mounted) return;
      setState(() {
        _resultStatus = status;
        _resultMessage = msg;
        _resultPackage = pkg;
        _busy = false;
        _percent = status == 'success' ? 1 : _percent;
        _phase = status == 'success' ? Phase.inspected : Phase.inspected;
        _phaseLabel = '';
      });
      _refreshInstalled();
    }
  }

  void _scrollLogs() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_logScroll.hasClients) {
        _logScroll.animateTo(
          _logScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _pick() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _phase = Phase.importing;
      _phaseLabel = '导入文件';
      _percent = 0;
      _message = '正在打开文件选择器……';
      _resultStatus = null;
      _resultMessage = null;
      _inspection = null;
      _logs
        ..clear()
        ..add(LogLine('app', '选择 XAPK 文件'));
    });
    try {
      final r = await engine.pick();
      if (!mounted) return;
      if (r['cancelled'] == true) {
        setState(() {
          _busy = false;
          _phase = _inspection == null ? Phase.idle : Phase.inspected;
          _phaseLabel = '';
        });
        if (r['error'] != null) _toast('导入失败：${r['error']}');
        return;
      }
      setState(() {
        _percent = 1;
        _message = '解析包信息……';
        _phaseLabel = '解析';
      });
      await _inspectAndShow();
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _toast('出错了：$e');
      }
    }
  }

  Future<void> _inspectAndShow() async {
    final ins = await engine.inspect();
    if (!mounted) return;
    setState(() {
      _inspection = ins;
      _busy = false;
      _phase = Phase.inspected;
      _phaseLabel = '';
      _percent = 0;
      if (ins.failure != null) {
        _resultStatus = 'failure';
        _resultMessage = ins.failure;
      }
    });
  }

  Future<void> _install() async {
    final ins = _inspection;
    if (ins == null || _busy) return;
    if (!_installAllowed) {
      _toast('需要先允许“安装未知应用”');
      await engine.openInstallSettings();
      return;
    }
    setState(() {
      _busy = true;
      _phase = Phase.installing;
      _phaseLabel = '准备安装会话';
      _percent = 0;
      _message = '';
      _resultStatus = null;
      _resultMessage = null;
      _logs.add(LogLine('app', '开始安装：${ins.displayName}'));
    });
    try {
      await engine.keepScreen(true);
      await engine.install(obbs: _withObbs && _storageAllowed && ins.obbs.isNotEmpty);
    } catch (e) {
      engine.keepScreen(false);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _phase = Phase.inspected;
        _resultStatus = 'failure';
        _resultMessage = '$e';
      });
    }
  }

  Future<void> _writeObbsOnly() async {
    if (_busy) return;
    if (!_storageAllowed) {
      _toast('需要“所有文件访问权限”才能写入 OBB');
      await engine.openStorageSettings();
      return;
    }
    setState(() {
      _busy = true;
      _resultStatus = null;
      _resultMessage = null;
      _logs.add(LogLine('app', '仅写入 OBB'));
    });
    try {
      final r = await engine.writeObbs();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _resultStatus = r['ok'] == true ? 'success' : 'failure';
        _resultMessage = r['ok'] == true ? 'OBB 已写入 Android/obb' : '写入失败：${r['reason']}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _resultStatus = 'failure';
        _resultMessage = '$e';
      });
    }
  }

  Future<void> _launch() async {
    final pkg = _resultPackage ?? _inspection?.packageName;
    if (pkg == null) return;
    final ok = await engine.launch(pkg);
    if (!ok) _toast('未找到可启动的入口');
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _reset() {
    setState(() {
      _phase = Phase.idle;
      _inspection = null;
      _resultStatus = null;
      _resultMessage = null;
      _logs.clear();
      _percent = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ins = _inspection;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(device: _device),
                if (!_installAllowed) _permissionBanner(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (ins == null && _phase != Phase.importing) _dropZone() else ...[
                          if (_phase == Phase.importing) _importCard(),
                          if (ins != null) ...[
                            _packageCard(ins),
                            if (_resultStatus != null) _resultCard(),
                            const SizedBox(height: 14),
                            if (ins.splits.isNotEmpty) _splitsPanel(ins),
                            if (ins.obbs.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              _obbsPanel(ins),
                            ],
                            const SizedBox(height: 14),
                            _actionBar(ins),
                          ],
                        ],
                        if (_phase == Phase.installing) ...[
                          const SizedBox(height: 14),
                          _progressCard(),
                        ],
                        const SizedBox(height: 14),
                        _logPanel(),
                        const SizedBox(height: 6),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────── 首页 / 空态 ───────────────────────────

  Widget _dropZone() {
    return _Panel(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 40),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: Palette.amberSoft,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Palette.amber.withValues(alpha: 0.35)),
            ),
            child: const Icon(Icons.file_upload_outlined, size: 34, color: Palette.amber),
          ),
          const SizedBox(height: 22),
          const Text(
            '把 XAPK 装上手机',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.3),
          ),
          const SizedBox(height: 8),
          const Text(
            '无需合并、无需电脑转码。直接读取 XAPK 里的 split APK，\n'
            '用系统安装会话原样安装，签名与官方版本保持一致。',
            textAlign: TextAlign.center,
            style: TextStyle(color: Palette.muted, fontSize: 13, height: 1.6),
          ),
          const SizedBox(height: 26),
          FilledButton.icon(
            onPressed: _busy ? null : _pick,
            icon: const Icon(Icons.folder_open, size: 20),
            label: const Text('选择 .xapk 文件'),
          ),
          const SizedBox(height: 14),
          const Text(
            '支持 APKPure / APKMirror 下载的 XAPK、APKM、纯 split APK 包',
            style: TextStyle(color: Palette.skip, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _importCard() {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionTitle(icon: Icons.downloading, title: '正在导入'),
          const SizedBox(height: 14),
          LinearProgressIndicator(
            value: _percent > 0 ? _percent : null,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
          ),
          const SizedBox(height: 12),
          Text(
            _message.isEmpty ? '读取文件中……' : _message,
            style: const TextStyle(color: Palette.muted, fontSize: 12.5),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ─────────────────────────── 包信息 ───────────────────────────

  Widget _packageCard(Inspection ins) {
    final ver = ins.versionName ?? '版本未知';
    final code = ins.versionCode > 0 ? ' (${ins.versionCode})' : '';
    return _Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _appIcon(ins),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ins.displayName.isEmpty ? '未知应用' : ins.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.25),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${ins.packageName ?? "包名未知"} · $ver$code',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Palette.muted, fontSize: 11.5, fontFamily: 'monospace'),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _pill('${ins.splits.length} 个 APK'),
                        _pill(humanSize(ins.totalApkBytes)),
                        if (ins.minSdk > 0) _pill('minSdk ${ins.minSdk}'),
                        if (ins.obbs.isNotEmpty) _pill('OBB ${humanSize(ins.totalObbBytes)}'),
                        if (ins.installed) _pill('已安装', color: Palette.ok),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (ins.installed) ...[
            const SizedBox(height: 12),
            _updateNotice(ins),
          ],
        ],
      ),
    );
  }

  Widget _updateNotice(Inspection ins) {
    final oldCode = ins.installedVersionCode ?? 0;
    final newCode = ins.versionCode;
    final isDowngrade = newCode > 0 && oldCode > 0 && newCode < oldCode;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Palette.panelAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Palette.line),
      ),
      child: Row(
        children: [
          Icon(
            isDowngrade ? Icons.warning_amber_rounded : Icons.published_with_changes,
            size: 16,
            color: isDowngrade ? Palette.amber : Palette.ok,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isDowngrade
                  ? '设备上已有更高版本 ${ins.installedVersionName ?? oldCode}，覆盖安装可能被系统拒绝'
                  : '覆盖安装：${ins.installedVersionName ?? oldCode} → ${ins.versionName ?? newCode}',
              style: TextStyle(
                color: isDowngrade ? Palette.amber : Palette.muted,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _appIcon(Inspection ins) {
    return Container(
      width: 56,
      height: 56,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Palette.panelAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Palette.line),
      ),
      child: ins.icon == null
          ? const Icon(Icons.android, color: Palette.skip, size: 28)
          : Image.memory(ins.icon!, gaplessPlayback: true, fit: BoxFit.cover),
    );
  }

  // ─────────────────────────── 结果 ───────────────────────────

  Widget _resultCard() {
    final ok = _resultStatus == 'success';
    final aborted = !ok &&
        (_resultMessage?.contains('ABORTED') == true ||
            _resultMessage?.contains('被取消') == true);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: ok ? Palette.ok.withValues(alpha: 0.08) : Palette.bad.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: (ok ? Palette.ok : Palette.bad).withValues(alpha: 0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(ok ? Icons.check_circle_outline : Icons.error_outline,
                    size: 20, color: ok ? Palette.ok : Palette.bad),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ok ? '安装完成' : '安装失败',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: ok ? Palette.ok : Palette.bad,
                        ),
                      ),
                      if (_resultMessage != null && _resultMessage!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          _resultMessage!,
                          style: const TextStyle(color: Palette.muted, fontSize: 12, height: 1.45),
                        ),
                      ],
                      if (aborted) ...[
                        const SizedBox(height: 6),
                        const Text(
                          '没看到系统确认弹窗？多半是系统拦截了后台弹窗，或你点了取消。'
                          '再试一次即可；若反复如此，请在系统设置里允许本应用「显示弹出界面 / 后台弹出界面」。',
                          style: TextStyle(color: Palette.muted, fontSize: 11.5, height: 1.45),
                        ),
                      ],
                    ],
                  ),
                ),
                if (ok) ...[
                  TextButton(
                    onPressed: _launch,
                    child: const Text('打开应用', style: TextStyle(fontSize: 12.5)),
                  ),
                  TextButton(
                    onPressed: _reset,
                    child: const Text('完成', style: TextStyle(fontSize: 12.5)),
                  ),
                ],
              ],
            ),
            if (!ok) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  FilledButton.tonal(
                    onPressed: _busy ? null : _install,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    child: const Text('再试一次'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => engine.openInstallSettings(),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(fontSize: 12.5),
                    ),
                    child: const Text('安装权限设置'),
                  ),
                  if (_confirmBlocked) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () async {
                        final r = await engine.retryConfirm();
                        if (!mounted) return;
                        if (r) setState(() => _confirmBlocked = false);
                        _toast(r ? '已重新弹出系统安装确认' : '没有待确认的安装会话');
                      },
                      child: const Text('继续安装', style: TextStyle(fontSize: 12.5)),
                    ),
                  ],
                  const Spacer(),
                  TextButton(
                    onPressed: _reset,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(fontSize: 12.5),
                    ),
                    child: const Text('收起'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ─────────────────────────── splits ───────────────────────────

  Widget _splitsPanel(Inspection ins) {
    final groups = <String, List<SplitPart>>{};
    for (final s in ins.splits) {
      groups.putIfAbsent(s.type, () => []).add(s);
    }
    const order = ['base', 'abi', 'density', 'locale', 'feature'];
    const titles = {
      'base': '基础包',
      'abi': '架构 ABI',
      'density': '屏幕密度',
      'locale': '语言资源',
      'feature': '功能模块',
    };
    return _Panel(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionTitle(
            icon: Icons.widgets_outlined,
            title: '安装内容',
            trailing: Text(
              '${ins.splits.length} 个 split',
              style: const TextStyle(color: Palette.skip, fontSize: 11.5, fontFamily: 'monospace'),
            ),
          ),
          const SizedBox(height: 8),
          for (final k in order)
            if (groups[k] != null) _splitGroup(titles[k] ?? k, k, groups[k]!),
          const SizedBox(height: 4),
          const Text(
            '按名称推断的分组，仅供核对；实际安装由 PackageInstaller 原样提交。',
            style: TextStyle(color: Palette.skip, fontSize: 11, height: 1.5),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _splitGroup(String title, String type, List<SplitPart> parts) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              Text('${parts.length}',
                  style: const TextStyle(color: Palette.skip, fontSize: 11, fontFamily: 'monospace')),
            ],
          ),
          const SizedBox(height: 6),
          ...parts.map((p) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    _typeDot(type),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        p.shortName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Palette.muted,
                          fontSize: 11.5,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      humanSize(p.bytes),
                      style: const TextStyle(
                        color: Palette.skip,
                        fontSize: 11,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _typeDot(String type) {
    final color = switch (type) {
      'base' => Palette.amber,
      'abi' => const Color(0xFF7AA2F7),
      'density' => const Color(0xFF9ECE6A),
      'locale' => const Color(0xFFBB9AF7),
      _ => Palette.skip,
    };
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  // ─────────────────────────── OBB ───────────────────────────

  Widget _obbsPanel(Inspection ins) {
    return _Panel(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionTitle(
            icon: Icons.sd_storage_outlined,
            title: 'OBB 数据包',
            trailing: Text(
              humanSize(ins.totalObbBytes),
              style: const TextStyle(color: Palette.skip, fontSize: 11.5, fontFamily: 'monospace'),
            ),
          ),
          const SizedBox(height: 8),
          ...ins.obbs.map((o) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(Icons.insert_drive_file_outlined, size: 13, color: Palette.skip),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        o.shortName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Palette.muted, fontSize: 11.5, fontFamily: 'monospace'),
                      ),
                    ),
                    Text(humanSize(o.bytes),
                        style: const TextStyle(
                            color: Palette.skip, fontSize: 11, fontFamily: 'monospace')),
                  ],
                ),
              )),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  _storageAllowed
                      ? '安装成功后写入 /sdcard/Android/obb/${ins.packageName}'
                      : '缺少“所有文件访问权限”，OBB 无法写入',
                  style: TextStyle(
                    color: _storageAllowed ? Palette.skip : Palette.amber,
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
              ),
              if (!_storageAllowed)
                TextButton(
                  onPressed: engine.openStorageSettings,
                  child: const Text('去授权', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ─────────────────────────── 操作区 ───────────────────────────

  Widget _actionBar(Inspection ins) {
    final running = _phase == Phase.installing || _busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ins.obbs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  height: 28,
                  child: Checkbox(
                    value: _withObbs && _storageAllowed,
                    onChanged: _storageAllowed && ins.obbs.isNotEmpty
                        ? (v) => setState(() => _withObbs = v ?? false)
                        : null,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _withObbs = !_withObbs),
                    child: Text(
                      '安装时一并写入 OBB（${humanSize(ins.totalObbBytes)}）',
                      style: const TextStyle(color: Palette.muted, fontSize: 12.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: running ? null : _install,
                icon: Icon(_installAllowed ? Icons.system_update_alt : Icons.lock_outline, size: 19),
                label: Text(ins.installed ? '覆盖安装' : '安装到设备'),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: running ? null : _pick,
              child: const Text('换一个'),
            ),
          ],
        ),
        if (ins.obbs.isNotEmpty) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: running ? null : _writeObbsOnly,
            icon: const Icon(Icons.sd_storage_outlined, size: 16),
            label: const Text('只写 OBB（装完再补数据）', style: TextStyle(fontSize: 12.5)),
          ),
        ],
      ],
    );
  }

  // ─────────────────────────── 进度 & 日志 ───────────────────────────

  Widget _progressCard() {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Text(
                _phaseLabel.isEmpty ? '正在安装' : _phaseLabel,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
              const Spacer(),
              Text(
                '${(_percent * 100).clamp(0, 100).toStringAsFixed(0)}%',
                style: const TextStyle(
                  color: Palette.amber,
                  fontFamily: 'monospace',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: _percent <= 0 ? null : _percent.clamp(0, 1),
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
          ),
          const SizedBox(height: 10),
          Text(
            _message.isEmpty ? '等待系统确认安装弹窗……' : _message,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Palette.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _logPanel() {
    return _Panel(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.terminal, size: 14, color: Palette.skip),
              const SizedBox(width: 6),
              const Text(
                '运行日志',
                style: TextStyle(fontSize: 11.5, color: Palette.skip, fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              if (_logs.isNotEmpty) ...[
                GestureDetector(
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(
                      text: _logs
                          .map((l) => '${l.phase.padRight(8)}│ ${l.message}')
                          .join('\n'),
                    ));
                    _toast('日志已复制');
                  },
                  child: const Text(
                    '复制',
                    style: TextStyle(fontSize: 11, color: Palette.skip),
                  ),
                ),
                const SizedBox(width: 14),
                GestureDetector(
                  onTap: () => setState(_logs.clear),
                  child: const Text(
                    '清空',
                    style: TextStyle(fontSize: 11, color: Palette.skip),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Container(
            height: 132,
            decoration: BoxDecoration(
              color: const Color(0xFF0C0F13),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Palette.line),
            ),
            child: _logs.isEmpty
                ? const Center(
                    child: Text('暂无输出', style: TextStyle(color: Palette.skip, fontSize: 11)),
                  )
                : ListView.builder(
                    controller: _logScroll,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    itemCount: _logs.length,
                    itemBuilder: (_, i) {
                      final l = _logs[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          '${l.phase.padRight(8)}│ ${l.message}',
                          style: mono.copyWith(color: Palette.muted),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────── 通用件 ───────────────────────────

  Widget _permissionBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Palette.amber.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Palette.amber.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.shield_outlined, size: 18, color: Palette.amber),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              '还没允许“安装未知应用”。点右侧授权后返回，就能开始安装。',
              style: TextStyle(color: Palette.text, fontSize: 12, height: 1.4),
            ),
          ),
          TextButton(
            onPressed: () async {
              await engine.openInstallSettings();
            },
            child: const Text('去授权', style: TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: (color ?? Palette.skip).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: (color ?? Palette.skip).withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color ?? Palette.muted,
          fontSize: 10.5,
          fontFamily: 'monospace',
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ─────────────────────────── 无状态小组件 ───────────────────────────

class _Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const _Panel({required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Palette.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Palette.line),
      ),
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;
  const _SectionTitle({required this.icon, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: Palette.amber),
        const SizedBox(width: 7),
        Text(
          title,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: -0.1),
        ),
        const Spacer(),
        ?trailing,
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final Map<String, dynamic> device;
  const _Header({required this.device});

  @override
  Widget build(BuildContext context) {
    final sdk = device['sdk'];
    final release = device['release'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Palette.amber,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(Icons.android, size: 22, color: Color(0xFF1A1204)),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'XAPK 安装器',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.3),
              ),
              const SizedBox(height: 2),
              Text(
                sdk == null ? 'split APK · 保留原签名' : 'Android ${release ?? ''} · SDK $sdk · 保留原签名',
                style: const TextStyle(color: Palette.skip, fontSize: 11, fontFamily: 'monospace'),
              ),
            ],
          ),
          const Spacer(),
          Tooltip(
            message: '通过 PackageInstaller 多 APK 会话安装，保留原签名',
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Palette.panelAlt,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: Palette.line),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified_user_outlined, size: 13, color: Palette.ok),
                  SizedBox(width: 4),
                  Text(
                    'PI',
                    style: TextStyle(
                      color: Palette.muted,
                      fontSize: 10,
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
