import 'package:flutter_test/flutter_test.dart';
import 'package:xapk_installer/features/installer/data/models/inspection_model.dart';
import 'package:xapk_installer/features/installer/domain/entities/inspection_entity.dart';

void main() {
  group('InspectionModel', () {
    test('maps a successful payload into an entity', () {
      final model = InspectionModel.fromMap(<String, dynamic>{
        'ok': true,
        'displayName': 'Example',
        'packageName': 'com.example.app',
        'versionName': '2.1.0',
        'versionCode': 210,
        'minSdk': 24,
        'installed': true,
        'installedVersionName': '2.0.0',
        'installedVersionCode': 200,
        'splits': <dynamic>[
          <String, dynamic>{
            'file': 'base.apk',
            'bytes': 1024,
            'type': 'base',
            'label': 'base',
          },
          <String, dynamic>{
            'file': 'split_arm64.apk',
            'bytes': 2048,
            'type': 'abi',
            'label': 'arm64-v8a',
          },
        ],
        'obbs': <dynamic>[
          <String, dynamic>{'file': 'main.obb', 'bytes': 4096},
        ],
      });

      final inspection = model.toEntity();

      expect(inspection.failureReason, isNull);
      expect(inspection.displayName, 'Example');
      expect(inspection.isUpdate, isTrue);
      expect(inspection.splits, hasLength(2));
      expect(inspection.splits.first.kind, SplitPartKind.base);
      expect(inspection.splits.last.kind, SplitPartKind.abi);
      expect(inspection.totalApkBytes, 3072);
      expect(inspection.totalObbBytes, 4096);
      expect(inspection.obbs.single.shortName, 'main.obb');
    });

    test('keeps the failure reason and drops parts when ok is false', () {
      final inspection = InspectionModel.fromMap(<String, dynamic>{
        'ok': false,
        'reason': '不是有效的 XAPK',
        'splits': <dynamic>[
          <String, dynamic>{'file': 'base.apk', 'bytes': 1, 'type': 'base'},
        ],
      }).toEntity();

      expect(inspection.failureReason, '不是有效的 XAPK');
      expect(inspection.splits, isEmpty);
      expect(inspection.obbs, isEmpty);
    });

    test('falls back to safe defaults for missing fields', () {
      final inspection =
          InspectionModel.fromMap(<String, dynamic>{'ok': true}).toEntity();

      expect(inspection.displayName, '');
      expect(inspection.versionCode, 0);
      expect(inspection.minSdk, 0);
      expect(inspection.installed, isFalse);
      expect(inspection.splits, isEmpty);
    });

    test('unknown split types map to feature', () {
      final inspection = InspectionModel.fromMap(<String, dynamic>{
        'ok': true,
        'splits': <dynamic>[
          <String, dynamic>{'file': 'config.xx.apk', 'type': 'config'},
        ],
      }).toEntity();

      expect(inspection.splits.single.kind, SplitPartKind.feature);
    });
  });
}
