import 'package:firebase_auth/firebase_auth.dart';
import 'package:bill_app_me/core/database/record.dart' show RecordSchema;
import 'package:bill_app_me/core/sync/cloud.dart';
import 'dart:ffi' show Abi;
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:bill_app_me/app.dart';
import 'package:bill_app_me/core/database/book.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';

class _User extends Fake implements User {
  @override
  String get uid => 'admin-test';
}

class _Auth extends Fake implements FirebaseAuth {
  @override
  User? currentUser = _User();
}

class _TestCloud extends Fake implements Cloud {
  final payments = <Data>[];
  int sequence = 0;
  @override
  Future<Data> commit(String path, Data local) async {
    final result = Data.from(local)..remove('_op');
    final Data? payment = result.remove('_payment');
    if (payment != null) payments.add(payment);
    if (path.startsWith('bills/')) {
      result['number'] ??= 'AME-${(++sequence).toString().padLeft(6, '0')}';
    }
    result['version']++;
    return result;
  }
}

void main() {
  final line = {'name': 'കസേര', 'qty': 100, 'rate': 1500};
  final bill = BillCalculator.calculate({
    'lines': [
      line,
      {'name': 'Sound', 'qty': 1, 'rate': 200000},
    ],
    'received': 100000,
    'discount': 0,
    'name': 'Anu',
    'date': date(),
  });
  test('exact paise, advance, discount, settlement and invalid payments', () {
    expect(paise('3.05'), 305);
    expect(paise('1.1'), 110);
    expect(bill['total'], 350000);
    final paid = BillCalculator.payment(bill, 50000);
    expect(paid['due'], 200000);
    expect(BillCalculator.payment(paid, 200000)['status'], 'Paid');
    expect(BillCalculator([line], 250, 0).total, 149750);
    for (final n in [0, -1, 250001]) {
      expect(() => BillCalculator.payment(bill, n), throwsFormatException);
    }
    for (final raw in ['-1', '1.001', 'NaN', '1e3']) {
      expect(() => paise(raw), throwsFormatException);
    }
    expect(() => BillCalculator([line], 150001, 0), throwsFormatException);
    expect(
      () => BillCalculator.amount({'rate': 100, 'qty': -1}),
      throwsFormatException,
    );
  });
  const native = String.fromEnvironment('ISAR_LIBRARY');
  if (native.isNotEmpty) {
    late Directory dir;
    late Book book;
    late _TestCloud server;
    Future<Book> openBook() async {
      final db = await Isar.open([RecordSchema], directory: dir.path);
      return Book(
        db,
        'admin-test',
        server,
        auth: _Auth(),
        email: 'admin@example.test',
      )..reload(initial: true);
    }

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      for (final name in ['Lato', 'Archivo', 'Malayalam', 'Mono']) {
        await (FontLoader(
          name,
        )..addFont(rootBundle.load('assets/$name.ttf'))).load();
      }
      await Isar.initializeIsarCore(libraries: {Abi.current(): native});
    });
    setUp(() async {
      server = _TestCloud();
      dir = await Directory.systemTemp.createTemp('angel-test');
      book = await openBook();
    });
    tearDown(() async {
      book.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await dir.delete(recursive: true);
    });
    test(
      'persistence, atomic draft removal, snapshots, payment audit and version check',
      () async {
        book.local('drafts/new', {'name': 'Anu'});
        book.save('bills/a', bill, draft: 'drafts/new');
        expect(book.pending, contains('bills/a'));
        expect(book.bills.first['number'], isNull);
        await Future<void>.delayed(Duration.zero);
        final first = book.bills.first;
        expect(first['number'], 'AME-000001');
        book.save(
          'bills/a',
          BillCalculator.payment(first, 50000),
          payment: {'amount': 50000, 'method': 'Cash', 'date': date()},
        );
        await Future<void>.delayed(Duration.zero);
        expect(() => book.save('bills/a', first), throwsFormatException);
        book.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 100));
        book = await openBook();
        expect(book.rows['drafts/new'], isNull);
        expect(book.bills.first['due'], 200000);
        expect(server.payments.map((p) => p['amount']), [100000, 50000]);
      },
    );
    test('the guard and repository reject a terminated session', () {
      expect(book.authorized, isTrue);
      (book.auth as _Auth).currentUser = null;
      expect(book.authorized, isFalse);
      expect(() => book.save('bills/a', bill), throwsFormatException);
      expect(book.pending, isEmpty);
    });
    testWidgets('menu, catalogue, calendar and notes at compact width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      addTearDown(tester.view.reset);
      book.save('bills/a', bill);
      book.save('notes/a', {'bills': 'a', 'text': 'Call on Friday'});
      await tester.pump();
      await book.flush();
      await tester.pumpWidget(BillingApp(book: book));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      expect(find.text('Customers'), findsOneWidget);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Retry sync'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Items').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add item'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Chairs');
      await tester.enterText(find.byType(TextFormField).last, '12.50');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(book.list('items').first['rate'], 1250);
      for (final tab in ['Items', 'Calendar', 'Notes']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        if (const bool.fromEnvironment('SCREENSHOTS')) {
          await expectLater(
            find.byType(BillingApp),
            matchesGoldenFile('$tab.png'),
          );
        }
      }
      expect(find.text('Call on Friday'), findsOneWidget);
      await tester.tap(find.byTooltip('Add note'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Follow up');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(book.list('notes'), hasLength(2));
      book.local('prefs/theme', {'mode': 'dark'});
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Call on Friday'))).brightness,
        Brightness.dark,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
    testWidgets('mobile navigation, receipt, payments and editor', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.reset);
      book.save('bills/a', bill);
      book.save('items/i', {'name': 'കസേര', 'unit': 'piece', 'rate': 1500});
      await tester.pump();
      await book.flush();
      await tester.pumpWidget(BillingApp(book: book));
      await tester.pumpAndSettle();
      expect(find.text('Bill book'), findsOneWidget);
      if (const bool.fromEnvironment('SCREENSHOTS')) {
        await expectLater(
          find.byType(BillingApp),
          matchesGoldenFile('dashboard.png'),
        );
      }
      for (final tab in ['Items', 'Calendar', 'Notes', 'Bills']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Anu').first);
      await tester.pumpAndSettle();
      expect(find.text('Receipt preview'), findsOneWidget);
      await tester.ensureVisible(find.text('Record payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Record payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(book.bills.first['due'], 0);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('New bill').first);
      await tester.pumpAndSettle();
      expect(find.text('Generate bill'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, 'Rani');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add items'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('കസേര'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add selected (1)'));
      await tester.pumpAndSettle();
      if (const bool.fromEnvironment('SCREENSHOTS')) {
        await expectLater(
          find.byType(BillingApp),
          matchesGoldenFile('editor.png'),
        );
      }
      await tester.tap(find.text('Generate bill'));
      await tester.pumpAndSettle();
      expect(find.text('Receipt preview'), findsOneWidget);
      expect(book.bills, hasLength(2));
      await book.flush();
      await tester.pumpAndSettle();
      expect(book.bills.first['total'], 1500);
      expect(book.list('customers').first['name'], 'Rani');
      if (const bool.fromEnvironment('SCREENSHOTS')) {
        await expectLater(
          find.byType(BillingApp),
          matchesGoldenFile('receipt.png'),
        );
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
    testWidgets('settings color selection updates business color', (
      tester,
    ) async {
      await tester.pumpWidget(BillingApp(book: book));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('#13503C'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('#13503C'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('color_C62828')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select colour'));
      await tester.pumpAndSettle();
      expect(find.text('#C62828'), findsOneWidget);
      await tester.ensureVisible(find.text('Save business settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save business settings'));
      await tester.pumpAndSettle();
      expect(book.business['PaidColor'], 'C62828');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
    testWidgets('note editor supports cupertino time and notification toggle', (
      tester,
    ) async {
      await tester.pumpWidget(BillingApp(book: book));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Notes').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add note'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'Call for payment',
      );
      await tester.ensureVisible(find.text('Select time'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select time'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Set time'));
      await tester.pumpAndSettle();
      expect(find.text('9:00 AM'), findsOneWidget);
      await tester.ensureVisible(find.text('Local notification'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Local notification'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final saved = book.list('notes').first;
      expect(saved['followTime'], '09:00');
      expect(saved['notify'], isTrue);
      expect(saved['follow'], isNotNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }
}
