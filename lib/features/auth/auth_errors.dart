import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

String authMessage(String code) => switch (code) {
  'user-disabled' => 'Account disabled. Contact the owner.',
  'invalid-email' => 'Enter a valid email address.',
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' => 'Check your email and password.',
  'too-many-requests' => 'Too many attempts. Please try again later.',
  'network-request-failed' => 'Check your connection and retry.',
  'operation-not-allowed' => 'Email sign-in is unavailable. Contact the owner.',
  'user-token-expired' ||
  'invalid-user-token' => 'Session expired. Sign in again.',
  _ => 'Unable to complete the request. Please try again.',
};

Future<void> logOut(BuildContext context) async {
  try {
    await FirebaseAuth.instance.signOut();
  } on FirebaseException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(authMessage(e.code))));
    }
  }
}
