import 'package:flutter_test/flutter_test.dart';
import 'package:registro_elettronico/utils/app_update_checker.dart';

void main() {
  test('isNewer compares release tags', () {
    expect(AppUpdateChecker.isNewer('v1.2.1', '1.2.0'), isTrue);
    expect(AppUpdateChecker.isNewer('2.0', '1.9.9'), isTrue);
    expect(AppUpdateChecker.isNewer('v1.1.0', '1.2.0'), isFalse);
    expect(AppUpdateChecker.isNewer('1.2.0', '1.2.0'), isFalse);
    expect(AppUpdateChecker.isNewer('1.2', '1.2.0'), isFalse);
  });
}
