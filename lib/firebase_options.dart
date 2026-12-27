import 'package:firebase_core/firebase_core.dart';

/// Bootstrap for an unconfigured checkout. FlutterFire CLI replaces this file.
/// Without Dart options, Firebase uses Android's google-services.json resources.
class DefaultFirebaseOptions {
  static FirebaseOptions? get currentPlatform {
    const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const appId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
    const apiKey = String.fromEnvironment('FIREBASE_ANDROID_API_KEY');
    const sender = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    if ([projectId, appId, apiKey, sender].every((value) => value.isEmpty)) {
      return null;
    }
    if ([projectId, appId, apiKey, sender].any((value) => value.isEmpty)) {
      throw StateError('Incomplete Android Firebase configuration.');
    }
    return const FirebaseOptions(
      projectId: projectId,
      appId: appId,
      apiKey: apiKey,
      messagingSenderId: sender,
    );
  }
}
