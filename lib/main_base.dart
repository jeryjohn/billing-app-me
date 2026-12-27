
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'core/notifications/local_notifications.dart';
import 'features/auth/session.dart';
import 'features/auth/welcome.dart';

String firebaseStartupMessage(Object error) {
  if (error.toString().contains(
        'Failed to load FirebaseOptions from resource',
      ) ||
      error.toString().contains('Incomplete Android Firebase configuration')) {
    return kDebugMode
        ? 'Missing Firebase configuration for in.cherupuzha.angelbilling. '
              'Add the matching google-services.json to android/app/ and rebuild the app.'
        : 'This build is missing its Firebase configuration. Please contact the app administrator.';
  }
  return 'Firebase could not start. Restart the app or contact the app administrator.';
}

void _diagnose(String stage, Object error, StackTrace stack) {
  if (!kDebugMode) return;
  final code = error is FirebaseException ? error.code : error.runtimeType;
  debugPrint('Startup failed during $stage ($code)');
  debugPrintStack(stackTrace: stack, maxFrames: 5);
}

Future<void> mainBase(Future<FirebaseApp> Function() initializeFirebase) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await initializeFirebase();
  } catch (error, stack) {
    _diagnose('Firebase initialization', error, stack);
    runApp(Welcome(message: firebaseStartupMessage(error)));
    return;
  }

  try {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );
  } catch (error, stack) {
    _diagnose('Firestore initialization', error, stack);
    runApp(
      const Welcome(
        message:
            'The billing database could not start. Restart the app or contact the app administrator.',
      ),
    );
    return;
  }

  try {
    final crashlytics = FirebaseCrashlytics.instance;
    FlutterError.onError = crashlytics.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      crashlytics.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (error, stack) {
    _diagnose('Crashlytics initialization', error, stack);
  }
  await LocalNotifications.init();
  runApp(const Session());
}
