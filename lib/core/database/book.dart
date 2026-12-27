import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';
import '../../features/bills/calculator.dart';
import '../constants/business.dart';
import '../sync/cloud.dart';
import 'record.dart';
export '../../features/bills/calculator.dart';

class Book extends ChangeNotifier {
  final Isar db;
  final Cloud cloud;
  final String? email;
  final String user;
  final subs = <StreamSubscription>[];
  Timer? timer;
  bool alive = true, running = false, offline = false;
  final FirebaseAuth auth;
  bool get authorized => alive && auth.currentUser?.uid == user;
  Book(this.db, this.user, this.cloud, {this.email, required this.auth});
  static Future<Book> open(String user, {String? email}) async {
    final dir = (await getApplicationSupportDirectory()).path;
    final name =
        'angel_admin_${base64Url.encode(utf8.encode(user)).replaceAll('=', '')}';
    final db = await Isar.open([RecordSchema], directory: dir, name: name);
    final book = Book(
      db,
      user,
      Cloud(),
      email: email,
      auth: FirebaseAuth.instance,
    );
    if (!book.authorized) {
      await db.close();
      throw StateError('Session ended.');
    }
    book.reload(initial: true);
    book.subs.add(db.records.watchLazy().listen((_) => book.reload()));
    book.listen();
    book.timer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => book.flush(),
    );
    unawaited(book.flush());
    return book;
  }

  Map<String, Data> rows = {};
  Data get business => {...defaults, ...?rows['settings/business']};
  List<Data> list(String name, {bool archived = false}) => [
    for (final e in rows.entries)
      if (e.key.startsWith('$name/') &&
          !e.key.substring(name.length + 1).contains('/') &&
          (archived || e.value['archived'] != true))
        e.value,
  ];
  List<Data> get bills => list('bills')
    ..sort(
      (a, b) => ('${b['date']}${b['number']}').compareTo(
        '${a['date']}${a['number']}',
      ),
    );
  List<String> get pending =>
      rows.keys.where((p) => rows[p]!['_state'] == 'pending').toList();
  List<String> get conflicts =>
      rows.keys.where((p) => rows[p]!['_state'] == 'conflict').toList();
  final dirty = <String>{};
  void reload({bool initial = false}) {
    if (!alive || (!initial && dirty.isEmpty)) return;
    final keys = dirty.toList();
    final records = initial
        ? db.records.where().findAllSync()
        : db.records.getAllByPathSync(keys);
    dirty.clear();
    bool visible = initial;
    for (int i = 0; i < records.length; i++) {
      final r = records[i];
      final path = r?.path ?? keys[i];
      if (!path.startsWith('drafts/') && !path.startsWith('cursor/')) {
        visible = true;
      }
      if (r == null) {
        rows.remove(path);
        continue;
      }
      if (r.schema > 1) {
        throw StateError('Unsupported local format. Upgrade Angel Billing.');
      }
      rows[path] = {...jsonDecode(r.json) as Data, '_state': r.state};
    }
    if (visible) notifyListeners();
  }

  void put(String path, Data data, [String state = 'clean']) {
    dirty.add(path);
    db.records.putByPathSync(
      Record()
        ..path = path
        ..json = jsonEncode(data)
        ..state = state,
    );
  }

  void local(String path, Data? data) {
    if (!authorized) return;
    db.writeTxnSync(() {
      if (data == null) {
        dirty.add(path);
        db.records.deleteByPathSync(path);
      } else {
        put(path, data);
      }
    });
    reload();
  }

  void save(String path, Data data, {Data? payment, String? draft}) {
    if (!authorized) throw const FormatException('Session ended.');
    final old = rows[path];
    if (old != null &&
        (old['_state'] != 'clean' || old['version'] != data['version'])) {
      throw const FormatException(
        'Record changed or waiting for sync. Reopen after syncing.',
      );
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    Data row = {
      ...data,
      'id': path.split('/').last,
      'updatedAt': now,
      'createdAt': old?['createdAt'] ?? now,
      'version': old?['version'] ?? 0,
      '_op': uid(),
    }..remove('_state');
    if (path.startsWith('bills/')) {
      row = BillCalculator.calculate(row);
      if (old == null && row['received'] > 0) {
        payment = {
          'amount': row['received'],
          'date': row['date'],
          'method': row['method'] ?? 'Cash',
          'note': 'Advance',
        };
      }
      if (payment != null) {
        row['_payment'] = {
          ...payment,
          'admin': user,
          'id': uid(),
          'billId': row['id'],
        };
      }
    }
    db.writeTxnSync(() {
      put(path, row, 'pending');
      if (draft != null) {
        dirty.add(draft);
        db.records.deleteByPathSync(draft);
      }
    });
    reload();
    unawaited(flush());
  }

  void listen() {
    for (final name in [
      'bills',
      'customers',
      'items',
      'notes',
      'note_labels',
      'settings',
      'payments',
    ]) {
      final marker = 'cursor/$name';
      final int? since = rows[marker]?['time'];
      final sub = cloud
          .changes(name, since)
          .listen(
            (snap) {
              if (!authorized) return;
              if (name == 'bills' && offline != snap.metadata.isFromCache) {
                offline = snap.metadata.isFromCache;
                notifyListeners();
              }
              if (snap.metadata.isFromCache || snap.metadata.hasPendingWrites) {
                return;
              }
              db.writeTxnSync(() {
                int time = rows[marker]?['time'] ?? 0;
                for (final doc in snap.docs) {
                  final path = doc.reference.path;
                  final data = cloud.decode(doc);
                  final old = db.records.getByPathSync(path);
                  final int updated = data['updatedAt'] ?? 0;
                  if (updated > time) time = updated;
                  if (old == null ||
                      old.state == 'clean' &&
                          (jsonDecode(old.json)['version'] ?? 0) <=
                              (data['version'] ?? 0)) {
                    put(path, data);
                  }
                }
                if (time > 0) put(marker, {'time': time - 1});
              });
              if (name == 'bills') unawaited(flush());
            },
            onError: (_) {
              if (alive) {
                offline = true;
                notifyListeners();
              }
            },
          );
      subs.add(sub);
    }
  }

  Future<void> flush() async {
    if (running || !authorized) return;
    running = true;
    try {
      for (final path in pending) {
        if (!authorized) return;
        final row = rows[path]!;
        try {
          final remote = await cloud.commit(path, row);
          if (!authorized) return;
          offline = false;
          local(path, remote);
        } on Conflict {
          if (!authorized) return;
          db.writeTxnSync(() => put(path, row, 'conflict'));
          reload();
        } catch (_) {
          if (alive) {
            offline = true;
            notifyListeners();
          }
          break;
        }
      }
    } finally {
      running = false;
    }
  }

  Future<void> discard(String path) async {
    final remote = await cloud.fetch(path);
    if (authorized) local(path, remote);
  }

  @override
  void dispose() {
    alive = false;
    timer?.cancel();
    for (final s in subs) {
      s.cancel();
    }
    db.close();
    super.dispose();
  }
}
