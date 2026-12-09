import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'models.dart';
import 'oi.dart';
import 'theme.dart';

/// 四个界面状态：空态 / 检查 / 安装中 / 结果（成功或失败）。
enum Phase { idle, inspected, installing, done, failed }

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.themeController});

  final ThemeController themeController;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final XapkEngine _engine = XapkEngine();

  Phase _phase = Phase.idle;
  Inspection? _ins;
  Map<String, dynamic>? _device;
  bool _installAllowed = false;
  bool _storageAllowed = false;
  bool _withObbs = true;
  bool _busy = false;
  String _stage = '准备中';
  double _percent = 0;
  String _progressFile = '';
  int _totalBytes = 0;
  String _resultMessage = '';
  String _resultStatus = '';
  bool _confirmBlocked = false;
  DateTime? _installStartedAt;
  String _elapsedText = '—';

  final List<(String, String, String)> _logs = <(String, String, String)>[];
  StreamSubscription<Map<String, dynamic>>? _sub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sub = _engine.events.listen(_onEvent);
    _sub?.onError((Object e, StackTrace s) {
      _addLog('engine', '事件通道异常：$e');
    });
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    _engine.keepScreen(false);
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
    try {
      final device = await _engine.deviceInfo();
      final perms = await _engine.permissions();
      final last = await _engine.lastResult();
      if (!mounted) return;
      setState(() {
        _device = device;
        _installAllowed = perms['installAllowed'] == true || perms['install'] == true;
        _storageAllowed = perms['storageAllowed'] == true || perms['storage'] == true;
      });
      if (last != null) {
        await _applyResult(last, toast: false);
      }
    } catch (e) {
      _addLog('engine', '初始化失败：$e');
    }
  }

  Future<void> _refreshPermissions() async {
    try {
      final perms = await _engine.permissions();
      if (!mounted) return;
      setState(() {
        _installAllowed = perms['installAllowed'] == true || perms['install'] == true;
        _storageAllowed = perms['storageAllowed'] == true || perms['storage'] == true;
      });
    } catch (_) {
      // 忽略：下次回到前台再试
    }
  }

  Future<void> _pullResult() async {
    try {
      final last = await _engine.lastResult();
      if (last != null && mounted) await _applyResult(last, toast: false);
    } catch (_) {
      // 忽略
    }
  }

  void _addLog(String phase, String message) {
    final now = DateTime.now();
    final time = '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}';
    if (!mounted) return;
    final label = <String, String>{'installer': 'session', 'permit': 'perm'}[phase.toLowerCase()] ?? phase.toUpperCase();
    setState(() {
      _logs.add((label, time, message));
      if (_logs.length > 400) _logs.removeAt(0);
    });
  }

  void _onEvent(Map<String, dynamic> event) {
    switch (event['type']) {
      case 'progress':
        final phase = (event['phase'] ?? '').toString();
        final label = switch (phase) {
          'import' => '导入文件',
          'extract' => '解包 split APK',
          'session' => '写入安装会话',
          'obbs' => '写入 OBB',
          _ => '处理中',
        };
        final percent = (event['percent'] as num?)?.toDouble() ?? 0;
        if (!mounted) return;
        setState(() {
          _stage = label;
          _percent = (percent / 100).clamp(0.0, 1.0);
          if (_phase == Phase.idle || _phase == Phase.done || _phase == Phase.failed) {
            _phase = Phase.installing;
          }
        });
      case 'log':
        _addLog((event['phase'] ?? 'app').toString(), (event['message'] ?? '').toString());
      case 'confirm':
        final blocked = event['blocked'] == true;
        if (blocked && !_confirmBlocked) {
          setState(() => _confirmBlocked = true);
          _addLog('confirm', '系统确认页没有弹出，正在从当前界面重试');
          Timer(const Duration(milliseconds: 700), () async {
            try {
              await _engine.retryConfirm();
            } catch (_) {
              // 忽略
            }
          });
        }
      case 'result':
        _applyResult(event, toast: true);
    }
  }

  Future<void> _applyResult(Map<String, dynamic> result, {required bool toast}) async {
    final status = (result['status'] ?? '').toString();
    final message = (result['message'] ?? '').toString();
    await _engine.keepScreen(false);
    if (!mounted) return;
    final started = _installStartedAt;
    if (started != null) {
      final d = DateTime.now().difference(started);
      _elapsedText = d.inSeconds < 60
          ? '${(d.inMilliseconds / 1000).toStringAsFixed(1)} s'
          : '${d.inMinutes} 分 ${d.inSeconds % 60} 秒';
    }
    setState(() {
      _busy = false;
      _resultStatus = status;
      _resultMessage = message.isEmpty ? (status == 'success' ? '安装成功' : '安装失败') : message;
      _phase = status == 'success' ? Phase.done : Phase.failed;
      if (status == 'success') {
        _percent = 1;
        _stage = '完成';
      }
    });
    await _refreshPermissions();
    final short = _resultMessage.length > 60 ? _resultMessage.substring(0, 60) : _resultMessage;
    final alreadyLogged = _logs.isNotEmpty && _logs.last.$3.contains(short);
    if (!alreadyLogged) _addLog('result', _resultMessage);
    if (toast) _toast(_resultMessage);
  }

  Future<void> _pick() async {
    if (_busy) return;
    if (!_installAllowed) {
      _toast('请先开启「安装未知应用」权限');
      await _engine.openInstallSettings();
      return;
    }
    setState(() => _busy = true);
    try {
      final res = await _engine.pick();
      if (res['cancelled'] == true) {
        setState(() => _busy = false);
        return;
      }
      final err = res['error'];
      if (err != null) {
        _addLog('app', '导入失败：$err');
        _toast('导入失败：$err');
        setState(() => _busy = false);
        return;
      }
      _addLog('app', '已导入 ${res['name']}（${humanSize((res['bytes'] as num?)?.toInt() ?? 0)}）');
      final ins = await _engine.inspect();
      if (!mounted) return;
      // 空包（zip 里没有任何 apk）按解析失败处理，避免进入无内容的检查页
      final failure = ins.failure ??
          (ins.splits.isEmpty ? 'XAPK 里没有找到 APK，可能不是有效的安装包' : null);
      setState(() {
        _busy = false;
        _ins = ins;
        _logs.clear();
        _withObbs = true;
        _confirmBlocked = false;
        _resultMessage = '';
        _resultStatus = '';
        _percent = 0;
        _stage = '准备中';
        _phase = failure != null ? Phase.failed : Phase.inspected;
        if (failure != null) {
          _resultStatus = 'failure';
          _resultMessage = failure;
        }
      });
      if (failure == null) {
        _addLog('app', '已导入 ${res['name']}（${humanSize((res['bytes'] as num?)?.toInt() ?? 0)}）');
        _addLog('parse', 'AndroidManifest · ${ins.splits.length} 个安装包');
        _addLog('check', '${ins.packageName ?? '未知包名'} · versionCode ${ins.versionCode}');
        _addLog(
          'obb',
          ins.obbs.isEmpty
              ? '未发现 OBB 数据包'
              : '${ins.obbs.length} 个数据包 · ${humanSize(ins.totalObbBytes)}',
        );
        _addLog(
          'ready',
          ins.installed
              ? '可覆盖 ${ins.installedVersionName ?? ''}（${ins.installedVersionCode}）'
              : '首次安装，等待确认',
        );
      }
    } catch (e) {
      _addLog('app', '选文件异常：$e');
      _toast('选文件异常：$e');
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _install() async {
    final ins = _ins;
    if (ins == null || _busy) return;
    if (!_installAllowed) {
      _addLog('permit', '还没有「安装未知应用」权限，正在打开系统设置');
      await _engine.openInstallSettings();
      _toast('请允许本应用安装其他应用，然后返回');
      return;
    }
    final writeObbs = _withObbs && _storageAllowed && ins.obbs.isNotEmpty;
    setState(() {
      _busy = true;
      _phase = Phase.installing;
      _percent = 0;
      _totalBytes = ins.totalApkBytes;
      _stage = '创建安装会话';
      _progressFile = '';
      _resultMessage = '';
      _resultStatus = '';
      _confirmBlocked = false;
      _installStartedAt = DateTime.now();
      _elapsedText = '—';
    });
    await _engine.keepScreen(true);
    _addLog('installer', '提交会话：${ins.splits.length} 个 APK${writeObbs ? ' + ${ins.obbs.length} 个 OBB' : ''}');
    try {
      await _engine.install(obbs: writeObbs);
    } catch (e) {
      await _engine.keepScreen(false);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _phase = Phase.failed;
        _resultStatus = 'failure';
        _resultMessage = '$e';
      });
      _addLog('result', '安装调用失败：$e');
    }
  }

  Future<void> _writeObbsOnly() async {
    if (_busy) return;
    if (!_storageAllowed) {
      await _engine.openStorageSettings();
      _toast('需要「所有文件访问」权限才能写 OBB');
      return;
    }
    setState(() => _busy = true);
    try {
      await _engine.writeObbs();
      _toast('OBB 已写入');
    } catch (e) {
      _toast('写 OBB 失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _launch() async {
    final pkg = _ins?.packageName ?? (_resultStatus == 'success' ? _ins?.packageName : null);
    if (pkg == null) return;
    final ok = await _engine.launch(pkg);
    if (!ok) _toast('系统没有找到可启动的界面');
  }

  void _reset() {
    setState(() {
      _phase = Phase.idle;
      _ins = null;
      _logs.clear();
      _percent = 0;
      _stage = '准备中';
      _resultMessage = '';
      _resultStatus = '';
      _busy = false;
      _confirmBlocked = false;
      _installStartedAt = DateTime.now();
      _elapsedText = '—';
    });
  }

  void _toast(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  void _copyLogs() {
    if (_logs.isEmpty) return;
    final text = _logs.map((l) => '${l.$2} ${l.$1.padRight(9)} ${l.$3}').join('\n');
    Clipboard.setData(ClipboardData(text: text));
    _toast('日志已复制');
  }

  String get _deviceLine {
    final version = (_device?['release'] ?? _device?['android'])?.toString();
    final sdk = _device?['sdk']?.toString();
    if (version == null || sdk == null) return 'Android';
    return 'Android $version · SDK $sdk';
  }

  // ───────────────────────────── 界面 ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final ins = _ins;

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            OkTopBar(
              title: 'XAPK 安装器',
              subtitle: _deviceLine,
              onBack: _phase == Phase.idle ? null : _reset,
              trailing: OkThemeButton(controller: widget.themeController),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                child: KeyedSubtree(
                  key: ValueKey<Phase>(_phase),
                  child: switch (_phase) {
                    Phase.idle => _installAllowed ? _idleView() : _gateView(),
                    Phase.installing => _installingView(ins),
                    Phase.done => _resultView(true, ins),
                    Phase.failed => _resultView(false, ins),
                    Phase.inspected => _inspectView(ins!),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gateView() {
    final c = context.ok;
    final ready = _installAllowed;
    return OkScreen(
      <Widget>[
        const OkTitle(
          title: '先开启安装权限',
          lede: 'Android 要求单独授权。没有这项权限，本应用无法安装任何应用。',
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.lock_outline_rounded, size: 18, color: c.accentText),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '开启后返回本应用即可开始，选文件和安装都在本机完成。',
                  style: TextStyle(fontSize: 12, height: 1.5, color: c.accentText),
                ),
              ),
            ],
          ),
        ),
        OkCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              _permTile(
                icon: Icons.verified_user_outlined,
                title: '安装未知应用',
                sub: '允许把安装包交给系统安装器',
                allowed: _installAllowed,
                onTap: () async {
                  await _engine.openInstallSettings();
                },
              ),
              _permTile(
                icon: Icons.sd_storage_outlined,
                title: '读写 OBB 目录',
                sub: '仅带数据包的应用需要',
                allowed: _storageAllowed,
                optional: true,
                showDivider: true,
                onTap: () async {
                  await _engine.openStorageSettings();
                },
              ),
            ],
          ),
        ),
        OkKeyValue(
          pairs: <(String, String)>[
            ('当前状态', ready ? '已授权，可以安装' : '缺少必填权限'),
            ('设置路径', '应用管理 → 特殊权限'),
            ('说明', '装的时候系统还会再问一次'),
          ],
        ),
        OkCard(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _stepRow(1, '选择 .xapk / .apks / 单包 .apk 文件'),
              _stepRow(2, '在系统弹窗里点「安装」'),
              _stepRow(3, '装完可直接打开，数据保留'),
            ],
          ),
        ),
      ],
      actions: <Widget>[
        OkButton.primary(
          label: _installAllowed ? '已开启，继续' : '去开启安装权限',
          icon: _installAllowed ? Icons.check_rounded : Icons.settings_outlined,
          onTap: () async {
            if (_installAllowed) {
              await _refreshPermissions();
              return;
            }
            await _engine.openInstallSettings();
            _toast('开启后返回本应用即可');
          },
        ),
        OkButton.outline(
          label: '刷新状态',
          onTap: () async {
            await _refreshPermissions();
            _toast(_installAllowed ? '权限已就绪' : '还没有授权');
          },
        ),
      ],
      footnote: '开启后返回本应用会自动继续，不需要重新选文件。',
      pinActions: false,
    );
  }

  Widget _stepRow(int index, String text) {
    final c = context.ok;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.fill, shape: BoxShape.circle),
            child: Text(
              '$index',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: c.text2,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 12.5, color: c.text2)),
          ),
        ],
      ),
    );
  }

  Widget _permTile({
    required IconData icon,
    required String title,
    required String sub,
    required bool allowed,
    required VoidCallback onTap,
    bool optional = false,
    bool showDivider = false,
  }) {
    final c = context.ok;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 13, 10, 13),
          decoration: showDivider
              ? BoxDecoration(border: Border(top: BorderSide(color: c.line)))
              : null,
          child: Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: c.fill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: c.text2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                        if (optional) ...<Widget>[
                          const SizedBox(width: 6),
                          Text('可选',
                              style: TextStyle(fontSize: 11, color: c.text2)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(sub, style: TextStyle(fontSize: 11.5, color: c.text2)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OkChip(
                label: allowed ? '已允许' : '未允许',
                tone: allowed ? OkChipTone.ok : OkChipTone.neutral,
                dot: true,
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: c.text2),
            ],
          ),
        ),
      ),
    );
  }

  Widget _idleView() {
    final c = context.ok;
    return OkScreen(
      pinActions: false,
      <Widget>[
        const OkTitle(
          title: '把安装包装上手机',
          lede: '选 .xapk / .apks / 单包 .apk，原样交给系统安装器。签名不变，可以覆盖已安装的应用。',
        ),
        _dropZone(),
        OkCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _hintRow(Icons.verified_user_outlined, '保留原签名', '不重新打包，装完仍是官方包'),
              _hintRow(Icons.inventory_2_outlined, '分卷自动合并', 'base + ABI + 语言 + 密度一次装完'),
              _hintRow(Icons.sd_storage_outlined, 'OBB 一并落盘', '有数据包的 XAPK 会自动写入'),
            ],
          ),
        ),
        Text(
          '支持 .xapk / .apks / .apkm 分卷包，单包 APK 也可以直接选。',
          style: TextStyle(fontSize: 11.5, height: 1.5, color: c.text2),
        ),
      ],
      actions: <Widget>[
        OkButton.primary(
          label: _busy ? '导入中…' : '选择安装包',
          icon: Icons.folder_open_rounded,
          busy: _busy,
          onTap: _busy ? null : _pick,
        ),
      ],
      footnote: '文件只在本机解包，不上传任何服务器。',
    );
  }

  Widget _dropZone() {
    final c = context.ok;
    return GestureDetector(
      onTap: _busy ? null : _pick,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.line2, width: 1),
        ),
        child: Column(
          children: <Widget>[
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(Icons.unarchive_outlined, size: 24, color: c.accentText),
            ),
            const SizedBox(height: 12),
            Text(
              '点这里挑选文件',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.text),
            ),
            const SizedBox(height: 3),
            Text(
              '从「下载」里选 .xapk / .apk，或让文件管理器打开',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, height: 1.45, color: c.text2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hintRow(IconData icon, String title, String body) {
    final c = context.ok;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 15, color: c.text2),
          const SizedBox(width: 9),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: '$title　',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.text),
                  ),
                  TextSpan(
                    text: body,
                    style: TextStyle(fontSize: 12.5, color: c.text2),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _inspectView(Inspection ins) {
    final canWriteObbs = ins.obbs.isNotEmpty;
    final blocked = !_installAllowed;

    return OkScreen(
      <Widget>[
        OkTitle(
          title: blocked ? '还差一步' : '准备安装',
          lede: blocked
              ? '允许本应用安装未知应用后，就能把 XAPK 交给系统。'
              : '确认无误后交给系统安装器，签名与原应用保持一致。',
        ),
        OkAppTile(
          name: ins.displayName,
          packageName: ins.packageName ?? '',
          iconBytes: ins.icon,
          chip: ins.installed
              ? OkChip(label: '已安装 ${ins.installedVersionName ?? ''}', tone: OkChipTone.ok, dot: true)
              : null,
        ),
        if (blocked) _permissionRows(ins),
        if (blocked) _hintWell('开启后返回本应用，会继续刚才那次安装，不用重新选文件。'),
        if (blocked && ins.splits.isNotEmpty)
          OkKeyValue(
            pairs: <(String, String)>[
              ('待安装', '${ins.displayName} ${ins.versionName ?? ''}'),
              ('包名', ins.packageName ?? '未知'),
              ('已安装', ins.installedVersionName == null
                  ? '未安装'
                  : '${ins.installedVersionName} (${ins.installedVersionCode})'),
              ('安装包', '${ins.splits.length} 个 · ${humanSize(ins.totalApkBytes)}'),
            ],
          ),
        if (!blocked) ...<Widget>[
          _factsRow(ins),
          if (canWriteObbs) _obbToggle(ins),
          _partsSection(ins),
          _statusLine(ins, canWriteObbs),
          if (_logs.isNotEmpty) OkLogPanel(lines: _logs, maxHeight: 220, onCopy: _copyLogs),
        ],
      ],
      actions: blocked
          ? <Widget>[
              OkButton.primary(
                label: '去开启',
                icon: Icons.settings_outlined,
                onTap: () async {
                  await _engine.openInstallSettings();
                  _toast('打开后请允许「安装未知应用」');
                },
              ),
              OkButton.outline(
                label: '稍后',
                onTap: () => _toast('系统会在安装时再次确认'),
              ),
            ]
          : <Widget>[
              OkButton.primary(
                label: ins.isUpdate ? '覆盖安装' : '安装到设备',
                icon: Icons.arrow_downward_rounded,
                busy: _busy,
                onTap: _busy ? null : _install,
              ),
              OkButton.outline(
                label: canWriteObbs && !_storageAllowed ? '仅写 OBB（先授权）' : '换一个安装包',
                onTap: canWriteObbs && !_storageAllowed ? _writeObbsOnly : _pick,
              ),
            ],
      footnote: blocked
          ? '设置路径：应用管理 → 特殊权限 → 安装未知应用'
          : (ins.isUpdate
              ? '将覆盖安装 ${ins.installedVersionName} · 签名保持一致'
              : '安装后由系统弹窗确认，请保持屏幕常亮'),
    );
  }

  Widget _hintWell(String text) {
    final c = context.ok;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: c.well,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, height: 1.5, color: c.text2),
      ),
    );
  }

  Widget _permissionRows(Inspection ins) {
    final c = context.ok;
    Widget row(IconData icon, String title, String sub, Widget chip) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.line)),
          ),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 16, color: c.text2),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title,
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.text)),
                    const SizedBox(height: 2),
                    Text(sub, style: TextStyle(fontSize: 11.5, height: 1.4, color: c.text2)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              chip,
            ],
          ),
        );

    return OkCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              children: <Widget>[
                Text('所需权限',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.text)),
                const Spacer(),
                Text('${(_installAllowed ? 1 : 0) + (_storageAllowed ? 1 : 0)} / ${1 + (ins.obbs.isNotEmpty ? 1 : 0)}',
                    style: TextStyle(fontSize: 11.5, color: c.text2)),
              ],
            ),
          ),
          row(Icons.android_rounded, '安装未知应用', '用于把多包安装交给系统安装器',
              OkChip(label: _installAllowed ? '已允许' : '未允许',
                  tone: _installAllowed ? OkChipTone.ok : OkChipTone.warn,
                  dot: true)),
          if (ins.obbs.isNotEmpty)
            row(Icons.sd_storage_outlined, '读写 OBB 目录', '仅有数据包的游戏需要',
                OkChip(label: _storageAllowed ? '已允许' : '未允许',
                    tone: _storageAllowed ? OkChipTone.ok : OkChipTone.warn,
                    dot: true)),
        ],
      ),
    );
  }

  Widget _factsRow(Inspection ins) {
    final c = context.ok;
    Widget cell(String label, String value) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: TextStyle(fontSize: 11, color: c.text2)),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                    fontFamily: 'monospace',
                    fontFamilyFallback: kMonoFallback,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        );

    return OkCard(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          children: <Widget>[
            cell('版本', '${ins.versionName ?? '未知'} (${ins.versionCode})'),
            VerticalDivider(width: 1, thickness: 1, color: c.line),
            cell('大小', humanSize(ins.totalApkBytes)),
            VerticalDivider(width: 1, thickness: 1, color: c.line),
            cell('最低系统', ins.minSdk == 0 ? '未知' : 'SDK ${ins.minSdk}'),
          ],
        ),
      ),
    );
  }

  Widget _obbToggle(Inspection ins) {
    final c = context.ok;
    return OkCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      child: Row(
        children: <Widget>[
          Icon(Icons.sd_storage_outlined, size: 16, color: c.text2),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('OBB 数据包 ${ins.obbs.length} 个 · ${humanSize(ins.totalObbBytes)}',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.text)),
                const SizedBox(height: 2),
                Text(_storageAllowed ? '安装时一并写入 /sdcard/Android/obb' : '需要「所有文件访问」权限才能写入',
                    style: TextStyle(fontSize: 11.5, color: c.text2)),
              ],
            ),
          ),
          Switch(
            value: _withObbs,
            onChanged: (v) => setState(() => _withObbs = v),
            activeThumbColor: const Color(0xFF1B1C22),
            activeTrackColor: c.accent,
          ),
        ],
      ),
    );
  }

  Widget _partsSection(Inspection ins) {
    final c = context.ok;
    final splits = List<SplitPart>.of(ins.splits);
    (String, Color) tagOf(SplitPart p) => switch (p.type) {
          'base' => ('BASE', c.accentText),
          'abi' => ('ABI', c.okText),
          'density' => ('DPI', c.text2),
          'locale' => ('LANG', c.text2),
          _ => ('FEAT', c.text2),
        };
    splits.sort((a, b) => a.type == 'base' ? -1 : (b.type == 'base' ? 1 : a.type.compareTo(b.type)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        OkSectionHead(title: '安装内容', count: '${splits.length} 个安装包'),
        Container(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.line),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 148),
            child: SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < splits.length; i++)
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      decoration: BoxDecoration(
                        border: i == 0 ? null : Border(top: BorderSide(color: c.line)),
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 42,
                            height: 19,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: c.fill,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              tagOf(splits[i]).$1,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: tagOf(splits[i]).$2,
                                fontFamily: 'monospace',
                                fontFamilyFallback: kMonoFallback,
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              splits[i].shortName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: c.text,
                                fontFamily: 'monospace',
                                fontFamilyFallback: kMonoFallback,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            humanSize(splits[i].bytes),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: c.text2,
                              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _statusLine(Inspection ins, bool canWriteObbs) {
    final c = context.ok;
    final text = canWriteObbs
        ? '将写入 ${ins.obbs.length} 个 OBB 数据包'
        : '无 OBB 数据包，由系统安装器直接接管';
    return Row(
      children: <Widget>[
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: canWriteObbs ? c.accent : c.ok, shape: BoxShape.circle),
        ),
        const SizedBox(width: 7),
        Expanded(child: Text(text, style: TextStyle(fontSize: 11.5, color: c.text2))),
      ],
    );
  }

  Widget _installingView(Inspection? ins) {
    final total = _totalBytes > 0 ? _totalBytes : (ins?.totalApkBytes ?? 0);
    final written = (_percent * total).round();
    return OkScreen(
      <Widget>[
        const OkTitle(
          title: '正在安装',
          lede: '已交给系统安装器，请保持屏幕常亮。',
        ),
        if (ins != null)
          OkAppTile(
            name: ins.displayName,
            packageName: ins.packageName ?? '',
            iconBytes: ins.icon,
            chip: ins.isUpdate ? const OkChip(label: '覆盖') : null,
          ),
        OkProgress(
          percent: _percent,
          label: _progressFile.isEmpty ? _stage : '$_stage · $_progressFile',
          detail: total == 0
              ? null
              : '${humanSize(written)} / ${humanSize(total)}',
          eta: _percent >= 1.0 ? '等待系统确认' : '系统确认窗口关闭后会自动继续',
        ),
        if (_logs.isNotEmpty)
          Expanded(
            child: OkLogPanel(
              lines: _logs,
              fill: true,
              anchorBottom: true,
              maxHeight: MediaQuery.sizeOf(context).height * 0.34,
              onCopy: _copyLogs,
            ),
          ),
      ],
      scrollable: false,
      actions: <Widget>[
        OkButton.primary(
          label: '安装中…',
          busy: true,
          onTap: null,
        ),
        OkButton.outline(label: '复制日志', onTap: _copyLogs),
      ],
      footnote: '系统弹窗关闭后会自动接着装，不用重新选文件。',
    );
  }

  bool get _blockedByRom =>
      _resultMessage.contains('ABORTED') ||
      _resultMessage.contains('BLOCKED') ||
      _confirmBlocked;

  Widget _resultView(bool success, Inspection? ins) {
    final files = ins?.splits.length ?? 0;
    final writeObbs = _withObbs && (_ins?.obbs.isNotEmpty ?? false);
    final restored = ins == null;
    return OkScreen(
      <Widget>[
        OkTitle(
          title: restored
              ? (success ? '上次安装成功' : '上次安装失败')
              : (success ? '安装完成' : '安装失败'),
          lede: restored
              ? (success ? '这是上一次的结果，换个安装包就能继续。' : _resultMessage)
              : success
                  ? '${ins.displayName} 已更新。'
                  : _blockedByRom
                      ? '系统拒绝了安装，多半是后台弹窗被限制。'
                      : '系统拒绝了这个安装，原因见下。',
        ),
        if (ins != null)
          OkAppTile(
            name: ins.displayName,
            packageName: ins.packageName ?? '',
            iconBytes: ins.icon,
            chip: success
                ? OkChip(label: ins.isUpdate ? '${ins.installedVersionName ?? '?'} → ${ins.versionName ?? '?'}' : (ins.versionName ?? ''),
                    tone: OkChipTone.ok, dot: true)
                : null,
          ),
        success
            ? OkNotice(
                tone: OkChipTone.ok,
                code: 'INSTALL_SUCCEEDED',
                title: '覆盖安装成功',
                body: '签名与原应用一致，数据保留。',
              )
            : OkNotice(
                code: _shortCode(_resultStatus, _resultMessage),
                title: _failureTitle(_resultMessage),
                body: _failureAdvice(_resultMessage),
              ),
        if (!restored && success)
          OkKeyValue(
            pairs: <(String, String)>[
              if (_elapsedText != '—') ('耗时', _elapsedText),
              ('安装包', '$files 个${writeObbs ? ' · OBB ${_ins?.obbs.length} 个' : ''}'),
              ('当前版本', '${ins.versionName ?? '未知'} (${ins.versionCode})'),
            ],
          )
        else if (!restored)
          OkKeyValue(
            pairs: <(String, String)>[
              ('发生时间', _nowHms()),
              ('已写入', '$files 个安装包'),
              ('尝试次数', '1 / 3'),
            ],
          ),
        if (_logs.isNotEmpty)
          OkLogPanel(
            lines: _logs.length > 4 ? _logs.sublist(_logs.length - 4) : _logs,
            maxHeight: 220,
            onCopy: _copyLogs,
          ),
      ],
      actions: success
          ? (restored
              ? <Widget>[
                  OkButton.primary(
                    label: '换个安装包',
                    icon: Icons.folder_open_rounded,
                    onTap: () async {
                      _reset();
                      await _pick();
                    },
                  ),
                  OkButton.outline(label: '完成', onTap: _reset),
                ]
              : <Widget>[
                  OkButton.primary(
                    label: '打开应用',
                    icon: Icons.open_in_new_rounded,
                    onTap: _launch,
                  ),
                  OkButton.outline(label: '完成', onTap: _reset),
                ])
          : <Widget>[
              OkButton.primary(
                label: '再试一次',
                icon: Icons.refresh_rounded,
                onTap: () async {
                  if (!_installAllowed) {
                    await _engine.openInstallSettings();
                    return;
                  }
                  await _install();
                },
              ),
              OkButton.outline(
                label: _blockedByRom ? '打开系统设置' : '换一个安装包',
                onTap: () async {
                  if (_blockedByRom) {
                    await _engine.openInstallSettings();
                  } else {
                    _reset();
                    await _pick();
                  }
                },
              ),
            ],
      footnote: success
          ? (restored
              ? '这是上一次的结果，换个安装包就能继续。'
              : _ins?.obbs.isNotEmpty == true
                  ? '数据包已就位，可以直接启动。'
                  : '安装已完成，可以直接启动。')
          : _blockedByRom
              ? '设置路径：应用管理 → 特殊权限 → 安装未知应用'
              : '换一个安装包再试，或换一台真机。',
    );
  }

  String _nowHms() {
    final n = DateTime.now();
    return '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}:${n.second.toString().padLeft(2, '0')}';
  }

  String _shortCode(String status, String message) {
    if (message.contains('ABORTED')) return 'INSTALL_FAILED_ABORTED';
    if (message.contains('INCOMPATIBLE')) return 'INSTALL_FAILED_INCOMPATIBLE';
    if (message.contains('CONFLICT')) return 'INSTALL_FAILED_UPDATE_INCOMPATIBLE';
    if (message.contains('NO_MATCHING_ABIS')) return 'INSTALL_FAILED_NO_MATCHING_ABIS';
    return status.isEmpty ? 'INSTALL_FAILED' : status.toUpperCase();
  }

  String _failureTitle(String message) {
    if (message.contains('ABORTED')) return '用户拒绝了本次安装';
    if (message.contains('NO_MATCHING_ABIS')) return '与当前设备不兼容';
    if (message.contains('UPDATE_INCOMPATIBLE')) return '签名冲突，需要先卸载';
    if (message.contains('INCOMPATIBLE')) return '系统版本或架构不匹配';
    return message.isEmpty ? '安装没有完成' : message;
  }

  String _failureAdvice(String message) {
    if (message.contains('ABORTED')) {
      return '允许「后台弹出界面」后重试；或在系统弹窗里点「安装」而不是返回。';
    }
    if (message.contains('NO_MATCHING_ABIS')) {
      return '这个包只带了别的 CPU 架构（如 armeabi-v7a），模拟器或本机装不上。';
    }
    if (message.contains('UPDATE_INCOMPATIBLE')) {
      return '已安装的应用签名不同。先卸载旧版，再装这个包。';
    }
    return '可以点上面的日志「复制」把原文发出来，便于定位。';
  }
}
