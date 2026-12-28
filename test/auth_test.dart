import 'package:bill_app_me/features/auth/login.dart';
import 'package:bill_app_me/features/auth/welcome.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

class TestAuth extends Fake implements FirebaseAuth {
  String? reset;
  int attempts = 0;
  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    attempts++;
    throw FirebaseAuthException(code: 'invalid-credential');
  }

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    reset = email;
  }
}

void main() {
  testWidgets(
    'login validates input, handles wrong credentials and resets without disclosing membership',
    (tester) async {
      final auth = TestAuth();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Login(auth: auth)),
        ),
      );
      expect(find.text('Register'), findsNothing);
      await tester.tap(find.text('Log in'));
      await tester.pump();
      expect(auth.attempts, 0);
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField).first,
        ' admin@example.test ',
      );
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(auth.reset, 'admin@example.test');
      expect(find.textContaining('check your inbox'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'invalid');
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();
      expect(auth.attempts, 1);
      expect(find.text('Check your email and password.'), findsOneWidget);
    },
  );
  testWidgets('splash screen renders lottie loader while loading', (
    tester,
  ) async {
    await tester.pumpWidget(const Welcome());
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(Lottie), findsOneWidget);
  });
}
