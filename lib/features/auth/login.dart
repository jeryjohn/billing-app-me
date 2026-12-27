import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'auth_errors.dart';

class Login extends StatefulWidget {
  final FirebaseAuth? auth;
  const Login({super.key, this.auth});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  String email = '', password = '', notice = '';
  bool busy = false;
  Future<void> submit(bool reset) async {
    if (busy) return;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
      setState(() => notice = authMessage('invalid-email'));
      return;
    }
    if (!reset && password.isEmpty) {
      setState(() => notice = 'Enter your password.');
      return;
    }
    setState(() {
      busy = true;
      notice = '';
    });
    final auth = widget.auth ?? FirebaseAuth.instance;
    try {
      if (reset) {
        await auth.sendPasswordResetEmail(email: email.trim());
        notice =
            'If this email is registered, check your inbox for a reset link.';
      } else {
        await auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
      }
    } on FirebaseAuthException catch (e) {
      notice = reset && e.code == 'user-not-found'
          ? 'If this email is registered, check your inbox for a reset link.'
          : authMessage(e.code);
    } on FirebaseException catch (e) {
      notice = authMessage(e.code);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.username],
        decoration: const InputDecoration(labelText: 'Admin email'),
        onChanged: (v) => email = v,
      ),
      const SizedBox(height: 14),
      TextField(
        obscureText: true,
        onSubmitted: (_) => submit(false),
        autofillHints: const [AutofillHints.password],
        decoration: const InputDecoration(labelText: 'Password'),
        onChanged: (v) => password = v,
      ),
      Text(notice),
      FilledButton(
        onPressed: busy ? null : () => submit(false),
        child: Text(busy ? 'Please wait…' : 'Log in'),
      ),
      TextButton(
        onPressed: busy ? null : () => submit(true),
        child: const Text('Forgot password?'),
      ),
    ],
  );
}
