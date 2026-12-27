import 'package:bill_app_me/main_base.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Android Firebase resource error identifies the required app and file',
    () {
      final message = firebaseStartupMessage(
        PlatformException(
          code: 'error',
          message: 'Failed to load FirebaseOptions from resource.',
        ),
      );
      expect(message, contains('in.cherupuzha.angelbilling'));
      expect(message, contains('google-services.json'));
    },
  );
  test(
    'other startup errors do not suggest replacing the configuration or expose details',
    () {
      final message = firebaseStartupMessage(StateError('private details'));
      expect(message, isNot(contains('google-services.json')));
      expect(message, isNot(contains('private details')));
    },
  );
}
