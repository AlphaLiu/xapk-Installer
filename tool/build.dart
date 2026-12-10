// 一键构建 APK：编译 → 重命名 → 归集到 dist/ → 可选安装到设备。
//
// 纯 Dart 实现（不依赖 shell / powershell），Windows / macOS / Linux 行为一致：
//
//   dart run tool/build.dart                    # release，输出 dist/XAPK-Installer-1.0.1.apk
//   dart run tool/build.dart --debug            # debug 版
//   dart run tool/build.dart --split-per-abi    # 每个 ABI 一个包
//   dart run tool/build.dart --label "我的安装器"  # 改应用显示名
//   dart run tool/build.dart --name MyApp --install
//
// 用 `dart run tool/build.dart --help` 查看全部参数。
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';


Future<void> main(List<String> argv) async {
  final args = _Args.parse(argv);
  if (args.help) {
    _usage();
    return;
  }

  final root = File.fromUri(Platform.script).parent.parent;
  final pubspec = _Pubspec.read(File('${root.path}/pubspec.yaml'));
  final outDir = Directory('${root.path}/${args.out}');
  final title = args.name ?? _titleFromName(pubspec.name);

  final version = '${pubspec.versionName}+${pubspec.buildNumber}';
  stdout.writeln('▸ 版本      $version');
  stdout.writeln('▸ 产物名    $title');
  stdout.writeln('▸ 变体      ${args.debug ? 'debug' : 'release'}'
      '${args.splitPerAbi ? '（按 ABI 拆分）' : ''}');

  final flutter = Platform.isWindows ? 'flutter.bat' : 'flutter';
  if (args.clean) {
    stdout.writeln('▸ flutter clean');
    final code = await _run(flutter, ['clean'], root.path);
    if (code != 0) exit(code);
  }

  final buildArgs = <String>[
    'build',
    'apk',
    args.debug ? '--debug' : '--release',
    if (args.splitPerAbi) '--split-per-abi',
    if (args.targetPlatform case final String platform) ...['--target-platform', platform],
  ];
  stdout.writeln('▸ $flutter ${buildArgs.join(' ')}');
  final startedAt = DateTime.now();

  // ---- 应用显示名：临时写 app/label.txt，构建结束后原样还原 ----
  final labelFile = File('${root.path}/android/app/label.txt');
  final previousLabel = labelFile.existsSync() ? labelFile.readAsStringSync() : null;
  if (args.label case final String label) {
    labelFile.parent.createSync(recursive: true);
    labelFile.writeAsStringSync(label);
    stdout.writeln('▸ 应用名    $label');
  }

  var code = 1;
  try {
    code = await _run(flutter, buildArgs, root.path);
  } finally {
    if (previousLabel != null) {
      labelFile.writeAsStringSync(previousLabel);
    } else if (labelFile.existsSync()) {
      labelFile.deleteSync();
    }
  }
  if (code != 0) {
    stderr.writeln('✗ 构建失败（flutter build 退出码 $code）');
    exit(code);
  }

  final apks = _collectApks(
    Directory('${root.path}/build/app/outputs/flutter-apk'),
    debug: args.debug,
    splitPerAbi: args.splitPerAbi,
  );
  if (apks.isEmpty) {
    stderr.writeln('✗ 没找到构建产物，检查 build/app/outputs/flutter-apk');
    exit(1);
  }

  outDir.createSync(recursive: true);
  final emitted = <File>[];
  for (final apk in apks) {
    final abi = args.splitPerAbi ? _abiOf(apk.uri.pathSegments.last) : null;
    final fileName = _rename(
      name: title,
      version: pubspec.versionName,
      abi: abi,
      debug: args.debug,
      keepOriginal: !args.rename,
      original: apk.uri.pathSegments.last,
    );
    final target = File('${outDir.path}/$fileName');
    apk.copySync(target.path);
    emitted.add(target);
    stdout.writeln('✓ ${_pretty(target.path)}  ${await _describe(target)}');
  }

  if (args.latest && emitted.length == 1) {
    final latest = File('${outDir.path}/$title-latest.apk')
      ..writeAsBytesSync(await emitted.single.readAsBytes());
    stdout.writeln('✓ ${_pretty(latest.path)}  （安装时可用这个固定文件名）');
  }

  if (args.install) {
    final adb = Platform.isWindows ? 'adb.exe' : 'adb';
    final serial = args.device;
    if (serial == null && !await _hasDevice(adb)) {
      stderr.writeln('✗ 没有检测到已连接的设备。启动模拟器/插上手机后重试，或加 --device <serial> 指定。');
      exit(1);
    }
    for (final apk in emitted) {
      final prefix = serial == null ? '' : '-s $serial ';
      stdout.writeln('▸ adb ${prefix}install -r ${_pretty(apk.path)}');
      final installCode = await _run(
        adb,
        [if (serial != null) ...['-s', serial], 'install', '-r', apk.path],
        root.path,
      );
      if (installCode != 0) exit(installCode);
    }
  }

  stdout.writeln('完成，用时 ${DateTime.now().difference(startedAt).inSeconds}s');
}

/// 把 `xapk_installer` 变成 `XAPK-Installer`：按 `_`/`-` 分词、首字母大写。
String _titleFromName(String name) {
  final known = {'xapk': 'XAPK', 'apk': 'APK', 'ui': 'UI', 'gui': 'GUI'};
  return name
      .split(RegExp(r'[_\-\s]+'))
      .where((w) => w.isNotEmpty)
      .map((w) => known[w.toLowerCase()] ?? '${w[0].toUpperCase()}${w.substring(1)}')
      .join('-');
}

String _rename({
  required String name,
  required String version,
  required String? abi,
  required bool debug,
  required bool keepOriginal,
  required String original,
}) {
  if (keepOriginal) return original;
  final parts = <String>[name, 'v$version', ?abi, if (debug) 'debug'];
  return '${parts.join('-')}.apk';
}

/// 按精确文件名挑产物：增量构建时文件可能没有被重写，不能靠 mtime 判断。
List<File> _collectApks(Directory dir, {required bool debug, required bool splitPerAbi}) {
  if (!dir.existsSync()) return const [];
  final variant = debug ? 'debug' : 'release';
  final pattern = splitPerAbi
      ? RegExp('^app-(arm64-v8a|armeabi-v7a|x86_64|x86)-$variant\\.apk\$')
      : RegExp('^app-$variant\\.apk\$');
  return dir
      .listSync()
      .whereType<File>()
      .where((f) => pattern.hasMatch(f.uri.pathSegments.last))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}

String? _abiOf(String fileName) {
  final match = RegExp(r'^app-(arm64-v8a|armeabi-v7a|x86_64|x86)-').firstMatch(fileName);
  return match?.group(1);
}

Future<String> _describe(File file) async {
  final bytes = await file.readAsBytes();
  final mb = (bytes.length / (1024 * 1024)).toStringAsFixed(1);
  final hash = sha256.convert(bytes).toString().substring(0, 16);
  return '$mb MB  sha256:$hash…';
}

String _pretty(String path) => path.replaceAll('\\', '/');

/// 是否有可用的 adb 设备（state 为 `device`，排除 offline/unauthorized）。
Future<bool> _hasDevice(String adb) async {
  try {
    final result = await Process.run(adb, ['devices'], runInShell: true);
    return (result.stdout as String)
        .split('\n')
        .skip(1)
        .any((line) => line.trim().endsWith('\tdevice'));
  } on ProcessException {
    return false;
  }
}

Future<int> _run(String exe, List<String> args, String cwd) async {
  final Process process;
  try {
    process = await Process.start(
      exe,
      args,
      workingDirectory: cwd,
      environment: await _environmentFor(exe),
      runInShell: true,
    );
  } on ProcessException catch (e) {
    stderr.writeln('✗ 无法启动 $exe：${e.message}');
    return 127;
  }
  // flutter 工具在 Windows 上也输出 UTF-8（√ 等符号），统一按 UTF-8 解码；
  // 允许坏字节，避免个别 GBK 输出导致异常。
  const decoder = Utf8Decoder(allowMalformed: true);
  await Future.wait([
    process.stdout.transform(decoder).listen(stdout.write).asFuture<void>(),
    process.stderr.transform(decoder).listen(stderr.write).asFuture<void>(),
  ]);
  return process.exitCode;
}

/// Gradle 9.5 内置的 Groovy 3 读不了 Java 26+ 的 class 文件，而插件 jni 的 Android 端
/// 仍是 Groovy 脚本，导致 JDK 27 下构建在语义分析阶段报 “Unsupported class file
/// major version”。若当前 JDK 过新，就在这台机器上找一个兼容的 JDK 交给 Gradle，
/// 这样无论 shell 的 JAVA_HOME 是什么，构建都能继续（本机没有时保持原样并让 Gradle 报错）。
const _maxGradleJava = 25;

Future<Map<String, String>?> _environmentFor(String exe) async {
  if (!exe.contains('flutter')) return null;
  final home = await _compatibleJavaHome();
  if (home == null) return null;
  return {...Platform.environment, 'JAVA_HOME': home};
}

Future<String?> _compatibleJavaHome() async {
  final current = Platform.environment['JAVA_HOME'];
  final currentMajor = current != null
      ? await _javaMajor('$current/bin/java')
      : await _javaMajor('java');
  if (currentMajor != null && currentMajor <= _maxGradleJava) return null;

  final candidates = <String>[
    if (Platform.environment['XAPK_GRADLE_JAVA_HOME'] case final String override) override,
    if (Platform.isMacOS) ...await _macOsJavaHomes(),
    ...await _scanJavaHomes(),
  ];
  for (final candidate in candidates) {
    final major = await _javaMajor('$candidate/bin/java');
    if (major == null || major > _maxGradleJava) continue;
    stdout.writeln('▸ Gradle 使用 Java $major：$candidate（当前 Java ${currentMajor ?? '未知'} 过新，会导致构建脚本解析失败）');
    return candidate;
  }
  stderr.writeln(
    '✗ 找不到 Java ${currentMajor ?? '（已安装的版本无法识别）'} 与 Gradle 兼容的 JDK，'
    '需要 Java $_maxGradleJava 或更低。请安装 JDK $_maxGradleJava 并执行 '
    'flutter config --jdk-dir=<路径>。',
  );
  return null;
}

Future<List<String>> _macOsJavaHomes() async {
  try {
    final result = await Process.run('/usr/libexec/java_home', ['-V']);
    return [
      for (final line in '${result.stderr}'.split('\n'))
        if (RegExp(r'^ +\d+').hasMatch(line))
          if (RegExp(r'(/\S+)$').firstMatch(line)?.group(1) case final String path) path,
    ];
  } on ProcessException {
    return const [];
  }
}

/// 手工解压的 JDK 不会注册到 java_home，按常见目录兜底扫描。
Future<List<String>> _scanJavaHomes() async {
  final home = Platform.environment['HOME'];
  if (home == null) return const [];
  final roots = <Directory>[
    Directory('$home/.jdks'),
    Directory('$home/Library/Java/JavaVirtualMachines'),
  ];
  final found = <String>[];
  for (final root in roots) {
    if (!root.existsSync()) continue;
    for (final entity in root.listSync()) {
      if (entity is! Directory) continue;
      for (final candidate in [entity, Directory('${entity.path}/Contents/Home')]) {
        if (File('${candidate.path}/bin/java').existsSync()) found.add(candidate.path);
      }
    }
  }
  return found;
}

/// 接受可执行文件的绝对路径，也接受裸命令名（交给 PATH 解析）。
Future<int?> _javaMajor(String javaPath) async {
  final isPath = javaPath.contains('/') || javaPath.contains(r'\');
  if (isPath && !File(javaPath).existsSync()) return null;
  try {
    final result = await Process.run(javaPath, ['-version'], runInShell: true);
    final match = RegExp(r'version "(?:1\.)?(\d+)').firstMatch('${result.stderr}${result.stdout}');
    return match == null ? null : int.tryParse(match.group(1)!);
  } on ProcessException {
    return null;
  }
}

class _Pubspec {
  _Pubspec(this.name, this.versionName, this.buildNumber);

  final String name;
  final String versionName;
  final String buildNumber;

  static _Pubspec read(File file) {
    final text = file.readAsStringSync();
    final name = RegExp(r'^name:\s*(\S+)', multiLine: true).firstMatch(text)?.group(1) ?? 'app';
    final version = RegExp(r'^version:\s*(\S+)', multiLine: true).firstMatch(text)?.group(1) ?? '1.0.0+1';
    final parts = version.split('+');
    return _Pubspec(name, parts.first, parts.length > 1 ? parts[1] : '1');
  }
}

class _Args {
  _Args({
    this.help = false,
    this.debug = false,
    this.splitPerAbi = false,
    this.clean = false,
    this.install = false,
    this.rename = true,
    this.latest = true,
    this.name,
    this.label,
    this.out = 'dist',
    this.targetPlatform,
    this.device,
  });

  final bool help;
  final bool debug;
  final bool splitPerAbi;
  final bool clean;
  final bool install;
  final bool rename;
  final bool latest;
  final String? name;
  final String? label;
  final String out;
  final String? targetPlatform;
  final String? device;

  static _Args parse(List<String> argv) {
    var help = false, debug = false, split = false, clean = false, install = false;
    var rename = true, latest = true;
    String? name, label, target, device;
    var out = 'dist';

    String valueOf(String flag, int i) {
      if (i + 1 >= argv.length) _fail('$flag 需要一个值');
      return argv[i + 1];
    }

    for (var i = 0; i < argv.length; i++) {
      switch (argv[i]) {
        case '-h' || '--help':
          help = true;
        case '--debug':
          debug = true;
        case '--split-per-abi':
          split = true;
        case '--clean':
          clean = true;
        case '--install':
          install = true;
        case '--no-rename':
          rename = false;
        case '--no-latest':
          latest = false;
        case '--name':
          name = valueOf('--name', i);
          i++;
        case '--label':
          label = valueOf('--label', i);
          i++;
        case '--out':
          out = valueOf('--out', i);
          i++;
        case '--target-platform':
          target = valueOf('--target-platform', i);
          i++;
        case '--device':
          device = valueOf('--device', i);
          i++;
        default:
          _fail('未知参数：${argv[i]}（--help 查看用法）');
      }
    }
    return _Args(
      help: help,
      debug: debug,
      splitPerAbi: split,
      clean: clean,
      install: install,
      rename: rename,
      latest: latest,
      name: name,
      label: label,
      out: out,
      targetPlatform: target,
      device: device,
    );
  }
}

Never _fail(String message) {
  stderr.writeln('✗ $message');
  exit(64);
}

void _usage() {
  stdout.writeln('''
用法：dart run tool/build.dart [选项]

  --debug                    构建 debug 版（默认 release）
  --split-per-abi            每个 ABI 单独出包
  --target-platform <abi>    只构建指定架构，如 android-arm64
  --name <名称>              产物文件名前缀（默认由 pubspec name 推导）
  --label <名称>             应用显示名（写入 AndroidManifest 的 appLabel）
  --out <目录>               产物目录（默认 dist）
  --device <serial>          adb 设备序列号（多设备时必填）
  --clean                    构建前 flutter clean
  --install                  构建后 adb install -r
  --no-rename                保留 Flutter 原始文件名
  --no-latest                不写 <名称>-latest.apk 副本
  -h, --help                 显示本帮助
''');
}

