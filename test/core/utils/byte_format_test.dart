import 'package:flutter_test/flutter_test.dart';
import 'package:xapk_installer/core/utils/byte_format.dart';

void main() {
  group('formatBytes', () {
    test('keeps raw bytes below 1 KB', () {
      expect(formatBytes(0), '0 B');
      expect(formatBytes(512), '512 B');
    });

    test('renders whole kilobytes', () {
      expect(formatBytes(1024), '1 KB');
      expect(formatBytes(1536), '2 KB');
    });

    test('renders one-decimal megabytes', () {
      expect(formatBytes(1048576), '1.0 MB');
      expect(formatBytes(5 * 1048576 + 524288), '5.5 MB');
    });

    test('renders two-decimal gigabytes', () {
      expect(formatBytes(1073741824), '1.00 GB');
      expect(formatBytes(2684354560), '2.50 GB');
    });
  });
}
