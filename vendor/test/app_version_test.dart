import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:passwala_vendor/core/constants/app_version.dart';

void main() {
  test('the version shown in the app is the version that is built', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('\nversion: $appVersion+$appBuild\n'),
    );
  });
}
