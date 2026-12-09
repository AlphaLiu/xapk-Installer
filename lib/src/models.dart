import 'dart:typed_data';

class SplitPart {
  final String file;
  final int bytes;
  final String type;
  final String label;
  SplitPart(this.file, this.bytes, this.type, this.label);

  String get shortName => file.split('/').last;

  static SplitPart fromMap(dynamic m) => SplitPart(
        m['file'] as String? ?? '',
        (m['bytes'] as num?)?.toInt() ?? 0,
        m['type'] as String? ?? 'feature',
        m['label'] as String? ?? '',
      );
}

class ObbPart {
  final String file;
  final int bytes;
  ObbPart(this.file, this.bytes);
  String get shortName => file.split('/').last;
  static ObbPart fromMap(dynamic m) =>
      ObbPart(m['file'] as String? ?? '', (m['bytes'] as num?)?.toInt() ?? 0);
}

class Inspection {
  final String displayName;
  final String? packageName;
  final String? versionName;
  final int versionCode;
  final int minSdk;
  final Uint8List? icon;
  final List<SplitPart> splits;
  final List<ObbPart> obbs;
  final bool installed;
  final String? installedVersionName;
  final int? installedVersionCode;
  final String? failure;

  Inspection({
    required this.displayName,
    required this.packageName,
    required this.versionName,
    required this.versionCode,
    required this.minSdk,
    required this.icon,
    required this.splits,
    required this.obbs,
    required this.installed,
    required this.installedVersionName,
    required this.installedVersionCode,
    this.failure,
  });

  int get totalApkBytes => splits.fold(0, (a, b) => a + b.bytes);
  int get totalObbBytes => obbs.fold(0, (a, b) => a + b.bytes);

  bool get isUpdate => installed;

  static Inspection fromMap(Map<dynamic, dynamic> m) {
    if (m['ok'] != true) {
      return Inspection(
        displayName: '',
        packageName: null,
        versionName: null,
        versionCode: 0,
        minSdk: 0,
        icon: null,
        splits: const [],
        obbs: const [],
        installed: false,
        installedVersionName: null,
        installedVersionCode: null,
        failure: m['reason'] as String? ?? '解析失败',
      );
    }
    final icon = m['icon'];
    return Inspection(
      displayName: m['displayName'] as String? ?? '',
      packageName: m['packageName'] as String?,
      versionName: m['versionName'] as String?,
      versionCode: (m['versionCode'] as num?)?.toInt() ?? 0,
      minSdk: (m['minSdk'] as num?)?.toInt() ?? 0,
      icon: icon is Uint8List ? icon : null,
      splits: ((m['splits'] as List?) ?? const []).map(SplitPart.fromMap).toList(),
      obbs: ((m['obbs'] as List?) ?? const []).map(ObbPart.fromMap).toList(),
      installed: m['installed'] == true,
      installedVersionName: m['installedVersionName'] as String?,
      installedVersionCode: (m['installedVersionCode'] as num?)?.toInt(),
    );
  }
}

String humanSize(int b) {
  if (b >= 1024 * 1024 * 1024) return '${(b / 1073741824).toStringAsFixed(2)} GB';
  if (b >= 1024 * 1024) return '${(b / 1048576).toStringAsFixed(1)} MB';
  if (b >= 1024) return '${(b / 1024).toStringAsFixed(0)} KB';
  return '$b B';
}
