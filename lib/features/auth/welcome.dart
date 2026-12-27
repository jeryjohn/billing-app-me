import 'auth_errors.dart';
import 'package:flutter/material.dart';

import '../../core/theme/theme.dart';
import 'login.dart';

class Welcome extends StatelessWidget {
  final String? message;
  final bool login;
  final VoidCallback? retry;
  const Welcome({super.key, this.login = false, this.message, this.retry});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.make(false),
    darkTheme: AppTheme.make(true),
    home: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              const Icon(Icons.receipt_long, size: 50),
              const SizedBox(height: 18),
              const Text(
                'Angel Travels & Mikhael Events',
                style: TextStyle(fontFamily: 'Archivo', fontSize: 24),
                textAlign: TextAlign.center,
              ),
              const Text('Cherupuzha  ·  8590896970'),
              const SizedBox(height: 28),
              if (login)
                const Login()
              else if (message == null)
                const CircularProgressIndicator()
              else
                Text(message!, textAlign: TextAlign.center),
              if (retry != null) ...[
                TextButton(onPressed: retry, child: const Text('Retry')),
                Builder(
                  builder: (c) => TextButton(
                    onPressed: () => logOut(c),
                    child: const Text('Log out'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
