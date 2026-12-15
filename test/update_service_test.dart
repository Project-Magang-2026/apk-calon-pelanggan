import 'package:flutter_aplikasi/services/update_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UpdateService.normalizeVersion', () {
    test('handles v.x.y.z tag format from GitHub Releases', () {
      expect(UpdateService.normalizeVersion('v.1.1.0'), '1.1.0');
      expect(UpdateService.normalizeVersion('V.1.0.1'), '1.0.1');
      expect(UpdateService.normalizeVersion('v1.0.2'), '1.0.2');
      expect(UpdateService.normalizeVersion('Version 1.1.0'), '1.1.0');
      expect(UpdateService.normalizeVersion('1.0.0+1'), '1.0.0+1');
      expect(UpdateService.normalizeVersion(''), '');
      expect(UpdateService.normalizeVersion('latest'), '');
    });
  });

  group('UpdateService.compareVersions', () {
    test('detects newer GitHub release when tag has v. prefix', () {
      expect(UpdateService.compareVersions('1.0.0', 'v.1.1.0'), lessThan(0));
      expect(UpdateService.compareVersions('1.0.0', 'v.1.0.1'), lessThan(0));
      expect(UpdateService.compareVersions('1.0.0', 'v1.0.2'), lessThan(0));
    });

    test('handles equal and older versions accurately', () {
      expect(UpdateService.compareVersions('1.1.0', 'v.1.1.0'), 0);
      expect(UpdateService.compareVersions('1.1.0', '1.1'), 0);
      expect(UpdateService.compareVersions('1.2.0', 'v.1.1.0'), greaterThan(0));
      expect(UpdateService.compareVersions('1.0.2', 'v.1.0.10'), lessThan(0));
    });

    test('compares optional build numbers when both are present', () {
      expect(UpdateService.compareVersions('1.1.0+1', '1.1.0+2'), lessThan(0));
      expect(UpdateService.compareVersions('1.1.0+2', '1.1.0+2'), 0);
      expect(
        UpdateService.compareVersions('1.1.0+3', '1.1.0+2'),
        greaterThan(0),
      );
    });
  });
}
