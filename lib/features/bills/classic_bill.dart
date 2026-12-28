part of '../../app.dart';

/// A ruled bill pad with the same snapshots and payment ledger as the receipt.
class ClassicBill extends StatelessWidget {
  final Data business, bill;
  final int part, count;
  const ClassicBill({
    super.key,
    required this.business,
    required this.bill,
    required this.part,
    required this.count,
  });

  static const ink = Color(0xff962743);
  static const pen = Color(0xff202e61);
  static const rule = BorderSide(color: Color(0xffbd6574), width: .75);
  static const heading = TextStyle(
    color: ink,
    fontSize: 11,
    fontWeight: FontWeight.bold,
  );
  static const entry = TextStyle(
    color: pen,
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
  );

  @override
  Widget build(BuildContext context) {
    final b = business, r = bill;
    final lines = (r['lines'] as List).skip(part * 10).take(10).toList();
    final last = part == count - 1;
    TableRow line(List<String> cells, {bool header = false}) => TableRow(
      decoration: header
          ? const BoxDecoration(
              color: Color(0xfffff5f5),
              border: Border(bottom: rule),
            )
          : null,
      children: [
        for (int i = 0; i < 4; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
            child: Text(
              cells[i],
              style: header ? heading : entry,
              textAlign: header || i == 2
                  ? TextAlign.center
                  : i == 1
                  ? TextAlign.left
                  : TextAlign.right,
            ),
          ),
      ],
    );
    Widget summary(String label, String value, {bool strong = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 5),
          child: pair(
            Text(label, style: heading),
            Text(
              value,
              style: entry.copyWith(
                fontSize: strong ? 14 : 11.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
    return Material(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
        child: Column(
          children: [
            if (b['logo'] != null)
              Image.memory(base64Decode(b['logo']), height: 34),
            Text(
              b['name'].toUpperCase(),
              textAlign: TextAlign.center,
              style: title.copyWith(fontSize: 17, color: ink),
            ),
            Text(
              b['address'].toUpperCase(),
              style: heading,
              textAlign: TextAlign.center,
            ),
            Text('Mob. ${b['phone']}', style: heading),
            const SizedBox(height: 12),
            pair(
              Text('No.  ${r['number'] ?? 'Draft'}', style: heading),
              Text('Date  ${pretty(r['date'])}', style: heading),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Name   ', style: heading),
                Expanded(
                  child: Text(r['name'], style: entry.copyWith(fontSize: 13)),
                ),
              ],
            ),
            if ((r['phone'] ?? '').isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(r['phone'], style: entry),
              ),
            const SizedBox(height: 5),
            Table(
              border: const TableBorder(
                top: rule,
                bottom: rule,
                left: rule,
                right: rule,
                verticalInside: rule,
              ),
              columnWidths: const {
                0: FlexColumnWidth(21),
                1: FlexColumnWidth(42),
                2: FlexColumnWidth(12),
                3: FlexColumnWidth(25),
              },
              children: [
                line(['Rate', 'Particulars', 'Qty', 'Amount'], header: true),
                for (final l in lines)
                  line([
                    money(l['rate']),
                    l['name'],
                    '${l['qty']}',
                    money(BillCalculator.amount(l)),
                  ]),
                TableRow(
                  children: [
                    SizedBox(height: 16.0 + (10 - lines.length) * 19),
                    for (int i = 0; i < 3; i++) const SizedBox.shrink(),
                  ],
                ),
              ],
            ),
            Container(
              decoration: const BoxDecoration(
                border: Border(left: rule, right: rule, bottom: rule),
              ),
              child: Column(
                children: [
                  if (last) ...[
                    if (r['discount'] > 0) ...[
                      summary('Subtotal', money(r['total'] + r['discount'])),
                      summary('Discount', money(r['discount'])),
                    ],
                    summary('Total', money(r['total']), strong: true),
                    summary('Received', money(r['received'])),
                    const Divider(height: 1, color: ink),
                    summary('Balance due', money(r['due']), strong: true),
                  ] else
                    summary('Continued on next page', '${part + 1} / $count'),
                ],
              ),
            ),
            const SizedBox(height: 24),
            pair(
              Text(
                count > 1 ? 'Page ${part + 1} / $count' : '',
                style: heading,
              ),
              ifSignature(last),
            ),
            if (last && (b['footer'] ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  b['footer'],
                  style: heading,
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget ifSignature(bool last) => last
      ? const SizedBox(
          width: 86,
          child: Column(
            children: [
              Divider(color: ink, height: 6),
              Text('Signature', style: heading),
            ],
          ),
        )
      : const SizedBox.shrink();
}
