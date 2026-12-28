import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'main_base.dart';

Future<void> main() {
  return mainBase(() {
    return Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  });
}
