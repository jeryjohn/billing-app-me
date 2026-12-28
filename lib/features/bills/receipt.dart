part of '../../app.dart';

class Receipt extends StatefulWidget {
  final String id;
  const Receipt({super.key, required this.id});
  @override
  State<Receipt> createState() => _ReceiptState();
}

class _ReceiptState extends State<Receipt> with SingleTickerProviderStateMixin {
  late final animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );
  final paper = GlobalKey();
  final pages = <GlobalKey>[];
  bool busy = false, started = false, classic = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!started) {
      started = true;
      replay();
    }
  }

  void replay() {
    if (MediaQuery.disableAnimationsOf(context)) {
      animation.value = 1;
      return;
    }
    animation.forward(from: 0).whenComplete(() {
      if (mounted) HapticFeedback.lightImpact();
    });
  }

  @override
  void dispose() {
    animation.dispose();
    super.dispose();
  }

  Future<Uint8List> capture(GlobalKey key) async {
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final scale = (12000 / boundary.size.height).clamp(0.1, 3.0);
    final image = await boundary.toImage(pixelRatio: scale);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  Future<void> export(String action, String number) async {
    if (busy) return;
    setState(() => busy = true);
    animation.value = 1;
    try {
      await WidgetsBinding.instance.endOfFrame;
      final png = action == 'image';
      late Uint8List bytes;
      if (png) {
        bytes = await capture(paper);
      } else {
        final pdf = pw.Document();
        for (final key in pages) {
          final photo = pw.MemoryImage(await capture(key));
          pdf.addPage(
            pw.Page(
              pageFormat: PdfPageFormat.a4,
              margin: const pw.EdgeInsets.all(24),
              build: (_) => pw.Align(
                alignment: pw.Alignment.topCenter,
                child: pw.Image(photo, fit: pw.BoxFit.contain),
              ),
            ),
          );
        }
        bytes = await pdf.save();
      }
      if (!mounted) return;
      final name =
          '$number${classic ? '-bill-pad' : ''}.${png ? 'png' : 'pdf'}';
      if (action == 'print') {
        await Printing.layoutPdf(name: name, onLayout: (_) async => bytes);
      } else if (action == 'save') {
        final saved = await const MethodChannel(
          'angel/files',
        ).invokeMethod<bool>('save', {'name': name, 'bytes': bytes});
        if (mounted && saved == true) {
          notify(context, 'PDF saved', type: ToastType.success);
        }
      } else {
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                bytes,
                mimeType: png ? 'image/png' : 'application/pdf',
              ),
            ],
            fileNameOverrides: [name],
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        notify(
          context,
          'Export failed. Try PDF or check available storage.',
          type: ToastType.failure,
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final b = c.watch<Book>();
    final path = 'bills/${widget.id}';
    final r = b.rows[path];
    if (r == null) {
      return Scaffold(appBar: AppBar(), body: empty('Bill unavailable'));
    }
    final ok =
        r['_state'] == 'clean' && r['cancelled'] != true && r['number'] != null;
    final List lines = r['lines'];
    final count = (lines.length / 10).ceil();
    while (pages.length < count) {
      pages.add(GlobalKey());
    }
    pages.length = count;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(c),
          icon: art(c, 14),
        ),
        title: const Text('Receipt preview'),
        actions: [
          if (r['cancelled'] != true)
            TextButton(
              onPressed: ok && !busy ? () => push(c, Editor(source: r)) : null,
              child: const Text('Edit'),
            ),
          PopupMenuButton<String>(
            enabled: !busy,
            tooltip: 'More actions',
            icon: const Icon(Icons.more_vert),
            itemBuilder: (_) => [
              for (final v in [
                'Replay print',
                'Duplicate',
                if (ok) ...['Share image', 'Cancel bill'],
              ])
                PopupMenuItem(value: v, child: Text(v)),
            ],
            onSelected: (v) async {
              if (v == 'Replay print') {
                replay();
              } else if (v == 'Cancel bill') {
                if (await confirm(
                      c,
                      'Cancel ${r['number']}? Payment history will be kept.',
                    ) &&
                    c.mounted) {
                  try {
                    b.save(path, {...r, 'cancelled': true});
                    notify(c, 'Bill cancelled.', type: ToastType.info);
                  } on FormatException catch (e) {
                    notify(c, e.message, type: ToastType.failure);
                  }
                }
              } else if (v == 'Share image') {
                export('image', r['number']);
              } else {
                push(c, Editor(source: r, duplicate: v == 'Duplicate'));
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Receipt')),
                ButtonSegment(value: true, label: Text('Bill pad')),
              ],
              selected: {classic},
              onSelectionChanged: busy
                  ? null
                  : (choice) {
                      setState(() => classic = choice.single);
                      replay();
                    },
            ),
            gap,
            if (!ok)
              Text(
                r['cancelled'] == true
                    ? 'CANCELLED'
                    : 'Sync to enable editing and sharing',
              ),
            if (!ok && r['_state'] == 'pending')
              TextButton(onPressed: b.flush, child: const Text('Retry sync')),
            Container(
              height: 28,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xffdad7ea),
                borderRadius: BorderRadius.circular(25),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xff232136),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: SizeTransition(
                sizeFactor: animation.drive(
                  CurveTween(curve: Curves.easeOutCubic),
                ),
                alignment: Alignment.bottomCenter,
                child: Container(
                  decoration: const BoxDecoration(
                    boxShadow: [
                      BoxShadow(color: Color(0x13000000), blurRadius: 10),
                    ],
                  ),
                  child: RepaintBoundary(
                    key: paper,
                    child: Theme(
                      data: AppTheme.make(false),
                      child: Column(
                        children: [
                          for (int i = 0; i < count; i++)
                            RepaintBoundary(
                              key: pages[i],
                              child: classic
                                  ? ClassicBill(
                                      business: b.business,
                                      bill: r,
                                      part: i,
                                      count: count,
                                    )
                                  : ReceiptWidget(
                                      business: b.business,
                                      bill: r,
                                      part: i,
                                      count: count,
                                    ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            gap,
            if (ok && r['due'] > 0)
              FilledButton(
                onPressed: () => pay(c, r),
                child: const Text('Record payment'),
              ),
            for (final p in b.list('$path/payments'))
              ListTile(
                title: Text('${money(p['amount'])} · ${p['method']}'),
                subtitle: Text('${pretty(p['date'])}  ${p['note'] ?? ''}'),
              ),
          ],
        ),
      ),
      bottomNavigationBar: !ok
          ? null
          : SafeArea(
              child: Panel(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: busy
                          ? null
                          : () => export('share', r['number']),
                      icon: art(c, 18, original: true),
                      label: Text(classic ? 'Share bill' : 'Share receipt'),
                    ),
                    Row(
                      spacing: 8,
                      children: [
                        for (final entry in [
                          ('Save PDF', 'save', 19),
                          ('Print', 'print', 20),
                        ])
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: busy
                                  ? null
                                  : () => export(entry.$2, r['number']),
                              icon: art(c, entry.$3),
                              label: Text(entry.$1),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class ReceiptWidget extends StatelessWidget {
  final Data business, bill;
  final int part, count;
  const ReceiptWidget({
    super.key,
    required this.business,
    required this.bill,
    required this.part,
    required this.count,
  });
  @override
  Widget build(BuildContext c) {
    final r = bill, b = business;
    final color = AppTheme.light.primary;
    Widget row(List<String> values, {bool heading = false}) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < 4; i++)
          Expanded(
            flex: [43, 22, 12, 23][i],
            child: Text(
              values[i],
              textAlign: i == 0 ? TextAlign.start : TextAlign.end,
              style: TextStyle(
                fontSize: heading ? 10 : 12,
                fontWeight: heading ? FontWeight.bold : null,
              ),
            ),
          ),
      ],
    );
    return Material(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (b['logo'] != null)
              Image.memory(base64Decode(b['logo']), height: 46),
            Text(
              'BILL / CASH & CREDIT',
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              b['name'].toUpperCase(),
              style: title.copyWith(color: color),
              textAlign: TextAlign.center,
            ),
            Text(
              '${b['address']} · Ph: ${b['phone']}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
            Divider(color: color, thickness: 2, height: 26),
            pair(
              small(c, 'CUSTOMER'),
              Text(
                r['number'] ?? 'Draft',
                style: const TextStyle(fontFamily: 'Mono', fontSize: 12),
              ),
            ),
            pair(Text(r['name'], style: bold), small(c, pretty(r['date']))),
            if ((r['phone'] ?? '').isNotEmpty)
              Align(alignment: Alignment.centerLeft, child: Text(r['phone'])),
            const Divider(height: 26),
            row(['PARTICULARS', 'RATE', 'QTY', 'AMOUNT'], heading: true),
            for (final l in (r['lines'] as List).skip(part * 10).take(10)) ...[
              const Divider(),
              row([
                l['name'],
                money(l['rate']),
                '${l['qty']}',
                money(BillCalculator.amount(l)),
              ]),
            ],
            const Divider(color: Colors.black87, thickness: 1.5, height: 28),
            if (part == count - 1) ...[
              if (r['discount'] > 0)
                pair(const Text('Discount'), Text(money(r['discount']))),
              pair(
                const Text('Total', style: bold),
                Text(money(r['total']), style: title),
              ),
              gap,
              pair(const Text('Received'), Text(money(r['received']))),
              const Divider(),
              pair(
                Text('Balance due', style: bold.copyWith(color: color)),
                Text(money(r['due']), style: title.copyWith(color: color)),
              ),
              const Divider(height: 28),
              Text(b['footer'], textAlign: TextAlign.center),
            ],
            if (count > 1) Text('${part + 1} / $count'),
          ],
        ),
      ),
    );
  }
}
