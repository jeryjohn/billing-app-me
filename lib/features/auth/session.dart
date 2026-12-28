import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/notifications/local_notifications.dart';
import '../../core/database/book.dart';
import 'auth_errors.dart';
import 'welcome.dart';

class Session extends StatefulWidget {
  const Session({super.key});
  @override
  State<Session> createState() => _SessionState();
}

class _SessionState extends State<Session> with WidgetsBindingObserver {
  final auth = FirebaseAuth.instance;
  late final StreamSubscription<User?> subscription;
  late final Timer timer;
  Book? book;
  String? message;
  bool login = false;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    subscription = auth.authStateChanges().listen(
      check,
      onError: (_) {
        lock('Unable to restore your session. Please retry.');
      },
    );
    timer = Timer.periodic(const Duration(minutes: 5), (_) => refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(refresh());
      book?.restoreReminders();
    }
  }

  void lock(String? error, {bool signedOut = false}) {
    generation++;
    if (signedOut || book != null) LocalNotifications.clear();
    book?.dispose();
    book = null;
    setState(() {
      login = signedOut;
      message = error;
    });
  }

  Future<void> refresh() async {
    final user = auth.currentUser;
    if (user == null || book == null) return;
    final epoch = generation;
    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      if (!mounted || epoch != generation) return;
      // An already verified session can continue working during connection loss.
      if ([
        'user-disabled',
        'user-not-found',
        'user-token-expired',
        'invalid-user-token',
      ].contains(e.code)) {
        lock(authMessage(e.code));
        try {
          await auth.signOut();
        } on FirebaseException catch (_) {
          // The session remains locked. The welcome screen allows a retry.
        }
      }
    }
  }

  Future<void> check(User? user) async {
    if (!mounted) return;
    lock(null, signedOut: user == null);
    if (user == null) return;
    final epoch = generation;
    bool current() =>
        mounted && generation == epoch && auth.currentUser?.uid == user.uid;
    try {
      final token = await user
          .getIdTokenResult(true)
          .timeout(const Duration(seconds: 18));
      if (!current()) return;
      if (token.signInProvider != 'password') {
        lock('Use email and password to sign in.');
        return;
      }
      final opened = await Book.open(user.uid, email: user.email);
      if (!current()) {
        opened.dispose();
        return;
      }
      setState(() => book = opened);
    } on TimeoutException {
      if (current()) lock('Connect to the internet to verify your session.');
    } on FirebaseException catch (e) {
      if (current()) lock(authMessage(e.code));
    } catch (_) {
      if (current()) lock('Unable to open the local database. Please retry.');
    }
  }

  @override
  void dispose() {
    generation++;
    timer.cancel();
    subscription.cancel();
    book?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => book != null
      ? BillingApp(key: ObjectKey(book), book: book!)
      : Welcome(
          login: login,
          message: message,
          retry: message == null ? null : () => check(auth.currentUser),
        );
}
