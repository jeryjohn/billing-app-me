import 'package:cloud_firestore/cloud_firestore.dart';
import '../../features/bills/calculator.dart';

class Conflict implements Exception {}

class Cloud {
  final db = FirebaseFirestore.instance;
  Data decode(DocumentSnapshot<Data> doc) {
    final data = doc.data()!;
    return {
      for (final e in data.entries)
        e.key: e.value is Timestamp
            ? (e.value as Timestamp).millisecondsSinceEpoch
            : e.value,
      'id': doc.id,
    };
  }

  Stream<QuerySnapshot<Data>> changes(String name, int? since) async* {
    Query<Data> q = name == 'payments'
        ? db.collectionGroup('payments')
        : db.collection(name);
    if (since != null) {
      q = q.where(
        'updatedAt',
        isGreaterThanOrEqualTo: Timestamp.fromMillisecondsSinceEpoch(since),
      );
    }
    // Page through server changes before tailing the latest timestamp.
    // Inclusive boundaries cover concurrent writes in the same millisecond.
    q = q.orderBy('updatedAt');
    Query<Data> page = q;
    while (true) {
      try {
        final batch = await page
            .limit(150)
            .get(const GetOptions(source: Source.server));
        if (batch.docs.isNotEmpty) {
          yield batch;
          final end = batch.docs.last;
          page = q.startAfterDocument(end);
          since = (end.data()['updatedAt'] as Timestamp).millisecondsSinceEpoch;
        }
        if (batch.size < 150) break;
      } on FirebaseException catch (e) {
        if (e.code != 'unavailable' && e.code != 'deadline-exceeded') rethrow;
        break;
      }
    }
    if (since != null) {
      q = q.startAt([Timestamp.fromMillisecondsSinceEpoch(since)]);
    }
    yield* q.snapshots(includeMetadataChanges: true);
  }

  Future<Data?> fetch(String path) async {
    final doc = await db.doc(path).get(const GetOptions(source: Source.server));
    return doc.exists ? decode(doc) : null;
  }

  Future<Data> commit(String path, Data local) async {
    final ref = db.doc(path);
    final op = db.doc('operations/${local['_op']}');
    await db.runTransaction((tx) async {
      if ((await tx.get(op)).exists) return;
      final snap = await tx.get(ref);
      final old = snap.data();
      final version = old?['version'] ?? 0;
      final Data? payment = local['_payment'];
      final data = Data.from(local)..removeWhere((k, v) => k.startsWith('_'));
      if (version != local['version'] &&
          !(payment != null && old != null && local['version'] > 0)) {
        throw Conflict();
      }
      if (path.startsWith('bills/')) {
        if (old == null) {
          final counter = db.doc('settings/counters');
          final settings = (await tx.get(db.doc('settings/business'))).data();
          final n = ((await tx.get(counter)).data()?['last'] ?? 0) + 1;
          data['number'] =
              '${settings?['prefix'] ?? 'AME'}-${n.toString().padLeft(6, '0')}';
          tx.set(counter, {
            'last': n,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } else if (payment != null) {
          try {
            data
              ..clear()
              ..addAll(BillCalculator.payment(old, payment['amount']));
          } on FormatException {
            throw Conflict();
          }
        } else if (old['received'] != data['received'] ||
            old['number'] != data['number'] ||
            old['cancelled'] == true) {
          throw Conflict();
        }
        if (payment != null) {
          data['lastPaymentId'] = payment['id'];
          tx.set(ref.collection('payments').doc(payment['id']), {
            ...payment,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
            'version': 1,
          });
        }
      }
      tx.set(ref, {
        ...data,
        'version': version + 1,
        'createdAt': old?['createdAt'] ?? FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.set(op, {'path': path, 'createdAt': FieldValue.serverTimestamp()});
    });
    return (await fetch(path))!;
  }
}
