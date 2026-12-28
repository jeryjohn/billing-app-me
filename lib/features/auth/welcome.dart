import 'auth_errors.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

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
      body: Builder(
        builder: (c) {
          final color = c.colors.primary;
          if (!login && message == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Lottie.asset(
                      'assets/loader.json',
                      width: 112,
                      height: 112,
                      delegates: LottieDelegates(
                        values: [
                          ValueDelegate.strokeColor(const ['**'], value: color),
                          ValueDelegate.color(const ['**'], value: color),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Billoraft by Mikhael Events',
                      style: TextStyle(
                        fontFamily: 'Archivo',
                        fontSize: 20,
                        color: c.colors.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset('assets/icon.png', width: 84, height: 84),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Billoraft by Mikhael Events',
                    style: TextStyle(fontFamily: 'Archivo', fontSize: 22),
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    'Cherupuzha  ·  8590896970',
                    style: TextStyle(color: c.colors.textSecondary),
                  ),
                  const SizedBox(height: 28),
                  if (login) const Login() else Text(message!, textAlign: TextAlign.center),
                  if (retry != null) ...[
                    TextButton(onPressed: retry, child: const Text('Retry')),
                    TextButton(
                      onPressed: () => logOut(c),
                      child: const Text('Log out'),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}
