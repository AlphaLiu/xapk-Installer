import 'dart:typed_data';

/// How a split APK participates in the install set.
enum SplitPartKind { base, abi, density, locale, feature }

/// One split APK inside the package.
class SplitPart {
  const SplitPart({
    required this.file,
    required this.bytes,
    required this.kind,
    required this.label,
  });

  final String file;
  final int bytes;
  final SplitPartKind kind;
  final String label;

  String get shortName => file.split('/').last;
}

/// One OBB data blob shipped alongside the APKs.
class ObbPart {
  const ObbPart({required this.file, required this.bytes});

  final String file;
  final int bytes;

  String get shortName => file.split('/').last;
}

/// Everything the installer needs to know about the picked package.
class Inspection {
  const Inspection({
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
    this.failureReason,
  });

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

  /// Non-null when the package could not be parsed.
  final String? failureReason;

  int get totalApkBytes => splits.fold(0, (sum, part) => sum + part.bytes);

  int get totalObbBytes => obbs.fold(0, (sum, part) => sum + part.bytes);

  bool get isUpdate => installed;
}
