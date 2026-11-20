import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/config/env.dart';

void main() {
  test('Env.assertConfigured throws when no config is supplied', () {
    // Tests run without --dart-define-from-file, so config is empty.
    expect(Env.assertConfigured, throwsStateError);
  });
}
