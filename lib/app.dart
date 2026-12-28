import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:auto_route/auto_route.dart';
import 'features/auth/auth_errors.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'core/database/book.dart';
import 'core/notifications/local_notifications.dart';
import 'core/theme/theme.dart';
import 'core/widgets/toast.dart';
part 'core/router/router.dart';
part 'core/widgets/common.dart';
part 'features/dashboard/dashboard.dart';
part 'features/bills/editor.dart';
part 'features/bills/receipt.dart';
part 'features/bills/classic_bill.dart';
part 'features/items/catalog.dart';
part 'features/calendar/calendar.dart';
part 'features/notes/notes.dart';
part 'features/settings/settings.dart';

class BillingApp extends StatefulWidget {
  final Book book;
  const BillingApp({super.key, required this.book});
  @override
  State<BillingApp> createState() => _BillingAppState();
}

class _BillingAppState extends State<BillingApp> {
  late final router = AppRouter(widget.book);
  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: widget.book,
    child: Builder(
      builder: (context) {
        final mode = context.select<Book, String>(
          (b) => b.rows['prefs/theme']?['mode'] ?? 'system',
        );
        return MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.make(false),
          darkTheme: AppTheme.make(true),
          themeMode: ThemeMode.values.byName(mode),
          routerConfig: router.config(),
        );
      },
    ),
  );
}
