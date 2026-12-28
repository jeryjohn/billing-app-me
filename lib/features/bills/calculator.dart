import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

typedef Data = Map<String, dynamic>;
String uid() => const Uuid().v4();
String date([DateTime? value]) =>
    DateFormat('yyyy-MM-dd').format(value ?? DateTime.now());
String pretty(String d) => DateFormat('dd MMM yyyy').format(DateTime.parse(d));
String decimal(int n) => '${n ~/ 100}.${(n % 100).toString().padLeft(2, '0')}';
String money(int n) =>
    '₹${NumberFormat(n % 100 == 0 ? '#,##,##0' : '#,##,##0.00', 'en_IN').format(n / 100)}';
int paise(String raw) {
  final s = raw.trim();
  if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(s)) {
    throw const FormatException(
      'Enter a positive amount with up to two decimal places.',
    );
  }
  final parts = s.split('.');
  return int.parse(parts.first) * 100 +
      (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
}

class BillCalculator {
  final int subtotal, discount, received;
  int get total => subtotal - discount;
  int get due => total - received;
  String get status => due == 0
      ? 'Paid'
      : received == 0
      ? 'Pending'
      : 'Partial';
  static int amount(Data line) {
    final int rate = line['rate'], qty = line['qty'];
    if (rate < 0 ||
        rate > 999999999999 ||
        qty <= 0 ||
        qty > 1000000 ||
        rate * qty > 999999999999) {
      throw const FormatException('Invalid quantity or rate.');
    }
    return rate * qty;
  }

  BillCalculator(List lines, this.discount, this.received)
    : subtotal = lines.fold<int>(0, (n, l) => n + amount(l)) {
    if (lines.isEmpty) throw const FormatException('Add at least one item.');
    if (discount >= subtotal) {
      throw const FormatException('Total after discount must be positive.');
    }
    if (received > total) {
      throw const FormatException('Amount received exceeds the bill total.');
    }
    if (subtotal > 999999999999 ||
        discount < 0 ||
        total <= 0 ||
        received < 0 ||
        due < 0) {
      throw const FormatException('Check items, discount and amount received.');
    }
  }
  static Data calculate(Data bill) {
    final c = BillCalculator(bill['lines'], bill['discount'], bill['received']);
    return {...bill, 'total': c.total, 'due': c.due, 'status': c.status};
  }

  static Data payment(Data b, int value) {
    if (value <= 0 || b['cancelled'] == true) {
      throw const FormatException('Payment unavailable.');
    }
    return calculate({...b, 'received': b['received'] + value});
  }
}
