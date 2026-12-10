import 'dart:typed_data';

import '../../domain/entities/inspection_entity.dart';

/// Maps the native inspection payload into domain entities.
class InspectionModel {
  const InspectionModel({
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

  factory InspectionModel.fromMap(Map<dynamic, dynamic> map) {
    final failure =
        map['ok'] == true ? null : map['reason'] as String? ?? '解析失败';
    final icon = map['icon'];
    final splits = failure == null
        ? ((map['splits'] as List?) ?? const <dynamic>[])
            .map(SplitPartModel.fromMap)
            .toList(growable: false)
        : const <SplitPartModel>[];
    final obbs = failure == null
        ? ((map['obbs'] as List?) ?? const <dynamic>[])
            .map(ObbPartModel.fromMap)
            .toList(growable: false)
        : const <ObbPartModel>[];
    return InspectionModel(
      displayName: map['displayName'] as String? ?? '',
      packageName: map['packageName'] as String?,
      versionName: map['versionName'] as String?,
      versionCode: (map['versionCode'] as num?)?.toInt() ?? 0,
      minSdk: (map['minSdk'] as num?)?.toInt() ?? 0,
      icon: icon is Uint8List ? icon : null,
      splits: splits,
      obbs: obbs,
      installed: map['installed'] == true,
      installedVersionName: map['installedVersionName'] as String?,
      installedVersionCode: (map['installedVersionCode'] as num?)?.toInt(),
      failureReason: failure,
    );
  }

  final String displayName;
  final String? packageName;
  final String? versionName;
  final int versionCode;
  final int minSdk;
  final Uint8List? icon;
  final List<SplitPartModel> splits;
  final List<ObbPartModel> obbs;
  final bool installed;
  final String? installedVersionName;
  final int? installedVersionCode;
  final String? failureReason;

  Inspection toEntity() => Inspection(
        displayName: displayName,
        packageName: packageName,
        versionName: versionName,
        versionCode: versionCode,
        minSdk: minSdk,
        icon: icon,
        splits: splits.map((part) => part.toEntity()).toList(growable: false),
        obbs: obbs.map((part) => part.toEntity()).toList(growable: false),
        installed: installed,
        installedVersionName: installedVersionName,
        installedVersionCode: installedVersionCode,
        failureReason: failureReason,
      );
}

class SplitPartModel {
  const SplitPartModel({
    required this.file,
    required this.bytes,
    required this.type,
    required this.label,
  });

  factory SplitPartModel.fromMap(dynamic map) => SplitPartModel(
        file: map['file'] as String? ?? '',
        bytes: (map['bytes'] as num?)?.toInt() ?? 0,
        type: map['type'] as String? ?? 'feature',
        label: map['label'] as String? ?? '',
      );

  final String file;
  final int bytes;
  final String type;
  final String label;

  SplitPart toEntity() => SplitPart(
        file: file,
        bytes: bytes,
        kind: _kindFrom(type),
        label: label,
      );

  static SplitPartKind _kindFrom(String type) => switch (type) {
        'base' => SplitPartKind.base,
        'abi' => SplitPartKind.abi,
        'density' => SplitPartKind.density,
        'locale' => SplitPartKind.locale,
        _ => SplitPartKind.feature,
      };
}

class ObbPartModel {
  const ObbPartModel({required this.file, required this.bytes});

  factory ObbPartModel.fromMap(dynamic map) => ObbPartModel(
        file: map['file'] as String? ?? '',
        bytes: (map['bytes'] as num?)?.toInt() ?? 0,
      );

  final String file;
  final int bytes;

  ObbPart toEntity() => ObbPart(file: file, bytes: bytes);
}
