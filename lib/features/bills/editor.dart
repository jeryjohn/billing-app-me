part of '../../app.dart';

class Editor extends StatefulWidget {
  final Data? source;
  final bool duplicate;
  const Editor({super.key, this.source, this.duplicate = false});
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late Book b;
  late Data d;
  int reset = 0;
  bool submitted = false;
  String get mode =>
      d['paymentMode'] ??
      ((int.tryParse(d['advance']) == 0 ||
              d['advance'] == '0.00' ||
              d['advance'] == '')
          ? 'Pending'
          : 'Partial');
  bool get editing => widget.source != null && !widget.duplicate;
  String get draft =>
      'drafts/${editing
          ? widget.source!['id']
          : widget.duplicate
          ? 'copy-${widget.source!['id']}'
          : 'new'}';
  List get lines => d['lines'];
  @override
  void initState() {
    super.initState();
    b = context.read<Book>();
    d = b.rows[draft] ?? initial();
  }

  Data initial() {
    final s = widget.source;
    return {
      'baseVersion': s?['version'],
      'name': s?['name'] ?? '',
      'customerId': s?['customerId'],
      'phone': s?['phone'] ?? '',
      'date': editing ? s!['date'] : date(),
      'event': editing ? s!['event'] : null,
      'discount': decimal(s?['discount'] ?? 0),
      'advance': editing ? decimal(s!['received']) : '0',
      'method': s?['method'] ?? 'Cash',
      'lines': [
        for (final l in s?['lines'] ?? [])
          {
            ...l as Data,
            'key': uid(),
            'rate': decimal(l['rate']),
            'qty': l['qty'].toString(),
          },
      ],
    };
  }

  void update() {
    b.local(draft, d);
    setState(() {});
  }

  Data line(Data l) => {
    'name': l['name'],
    'qty': int.tryParse(l['qty']) ?? 0,
    'rate': paise(l['rate']),
    'unit': l['unit'],
    'itemId': l['itemId'],
  };
  int amount(Data l) {
    try {
      return BillCalculator.amount(line(l));
    } on FormatException {
      return 0;
    }
  }

  int optional(String s) => s.trim().isEmpty ? 0 : paise(s);
  Data calculate({bool saving = false}) {
    final items = [for (final l in lines) line(l)];
    final discount = optional(d['discount']);
    final total = BillCalculator(items, discount, 0).total;
    final received = editing
        ? widget.source!['received'] as int
        : switch (mode) {
            'Paid' => total,
            'Pending' => 0,
            _ => optional(d['advance']),
          };
    if (saving &&
        !editing &&
        mode == 'Partial' &&
        (received <= 0 || received >= total)) {
      throw const FormatException(
        'For Partial, enter an amount above zero and below the total.',
      );
    }
    return BillCalculator.calculate({
      'lines': items,
      'discount': discount,
      'received': received,
    });
  }

  void submit() {
    if (submitted) return;
    FocusScope.of(context).unfocus();
    try {
      require(d['name'].trim().isNotEmpty, 'Enter a customer name.');
      if (editing) {
        require(
          d['baseVersion'] ==
              b.rows['bills/${widget.source!['id']}']?['version'],
          'Bill changed since this draft. Clear and reopen the bill before editing.',
        );
      }
      final data = calculate(saving: true);
      final id = editing ? widget.source!['id'] : uid();
      String? customer = d['customerId'];
      Data? newCustomer;
      if (customer == null) {
        customer = uid();
        newCustomer = {'name': d['name'].trim(), 'phone': d['phone']};
      }
      b.save(
        'bills/$id',
        {
          if (editing) ...widget.source!,
          ...data,
          'date': d['date'],
          'event': d['event'],
          'method': d['method'],
          'name': d['name'].trim(),
          'phone': d['phone'],
          'customerId': customer,
          'cancelled': false,
        },
        draft: draft,
        newCustomer: newCustomer,
      );
      submitted = true;
      notify(
        context,
        editing ? 'Bill updated.' : 'Bill saved.',
        type: ToastType.success,
      );
      if (editing) {
        Navigator.pop(context);
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => Receipt(id: id)),
        );
      }
    } on FormatException catch (e) {
      notify(context, e.message, type: ToastType.failure);
    }
  }

  void add(Data r) {
    lines.add({
      'key': uid(),
      'name': r['name'],
      'itemId': r['id'],
      'unit': r['unit'],
      'rate': decimal(r['rate']),
      'qty': '1',
    });
    update();
  }

  void picker() {
    String query = '';
    final chosen = <String>{};
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          final items = b
              .list('items')
              .where((r) => r['name'].toLowerCase().contains(query))
              .toList();
          return FractionallySizedBox(
            heightFactor: .85,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.viewInsetsOf(c).bottom + 12,
              ),
              child: Column(
                children: [
                  search(
                    c,
                    'Search items',
                    (v) => set(() => query = v.toLowerCase()),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final r = items[i];
                        return CheckboxListTile(
                          title: Text(r['name']),
                          subtitle: Text(money(r['rate'])),
                          value: chosen.contains(r['id']),
                          onChanged: (yes) => set(() {
                            if (yes!) {
                              chosen.add(r['id']);
                            } else {
                              chosen.remove(r['id']);
                            }
                          }),
                        );
                      },
                    ),
                  ),
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: () {
                          Navigator.pop(c);
                          String name = '', rate = '';
                          form(
                            context,
                            'One-time item',
                            (_, _) => [
                              field('Item name', name, (v) => name = v.trim()),
                              field(
                                'Rate (₹)',
                                rate,
                                (v) => rate = v,
                                numeric: true,
                              ),
                            ],
                            () {
                              require(name.isNotEmpty, 'Enter a name.');
                              add({
                                'name': name,
                                'rate': paise(rate),
                                'unit': 'piece',
                              });
                            },
                          );
                        },
                        child: const Text('Custom item'),
                      ),
                      FilledButton(
                        onPressed: chosen.isEmpty
                            ? null
                            : () {
                                for (final id in chosen) {
                                  add(b.rows['items/$id']!);
                                }
                                Navigator.pop(c);
                              },
                        child: Text('Add selected (${chosen.length})'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    Data? totals;
    String? error;
    try {
      totals = calculate();
    } on FormatException catch (e) {
      error = e.message;
    }
    final customers = c.watch<Book>().list('customers');
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(c),
          icon: art(c, 14),
        ),
        title: Text(editing ? 'Edit bill' : 'New bill'),
        actions: [
          TextButton(
            onPressed: () async {
              if (await confirm(c, 'Clear draft?') && c.mounted && mounted) {
                final previous = d;
                d = initial();
                reset++;
                update();
                final cleared = jsonEncode(d);
                notify(
                  c,
                  'Draft cleared.',
                  showUndo: true,
                  onUndo: () {
                    if (!mounted || submitted) return;
                    if (jsonEncode(d) != cleared) {
                      notify(
                        c,
                        'Draft changed. Your new entries were kept.',
                        type: ToastType.warning,
                      );
                      return;
                    }
                    d = previous;
                    reset++;
                    update();
                  },
                );
              }
            },
            child: const Text('Clear'),
          ),
        ],
      ),
      body: ListView(
        key: ValueKey(reset),
        padding: const EdgeInsets.all(16),
        children: [
          Panel(
            radius: 20,
            padding: 16,
            child: Column(
              children: [
                if (customers.isNotEmpty)
                  select(
                    'Choose customer',
                    d['customerId'],
                    customers.map<String>((r) => r['id']),
                    (id) {
                      final r = b.rows['customers/$id']!;
                      d
                        ..['name'] = r['name']
                        ..['phone'] = r['phone']
                        ..['customerId'] = id;
                      reset++;
                      update();
                    },
                    display: (id) =>
                        b.rows['customers/$id']?['name'] ?? d['name'],
                  ),
                field('CUSTOMER NAME', d['name'], (v) {
                  d['name'] = v;
                  d['customerId'] = null;
                  update();
                }),
                field('Phone (optional)', d['phone'], (v) {
                  d['phone'] = v;
                  update();
                }),
                dateField(c, 'BILL DATE', d['date'], (v) {
                  d['date'] = v;
                  update();
                }),
                if (d['event'] == null)
                  TextButton(
                    onPressed: () {
                      d['event'] = d['date'];
                      update();
                    },
                    child: const Text('+ Event date'),
                  )
                else
                  pair(
                    dateField(c, 'EVENT DATE', d['event'], (v) {
                      d['event'] = v;
                      update();
                    }),
                    IconButton(
                      onPressed: () {
                        d['event'] = null;
                        update();
                      },
                      icon: art(c, 16),
                    ),
                  ),
              ],
            ),
          ),
          gap,
          pair(
            small(c, 'LINE ITEMS'),
            OutlinedButton.icon(
              onPressed: picker,
              icon: art(c, 15),
              label: const Text('Add items'),
            ),
          ),
          for (final l in lines)
            Padding(
              key: ValueKey(l['key']),
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                child: Column(
                  children: [
                    pair(
                      Text(l['name'], style: bold),
                      IconButton(
                        tooltip: 'Remove',
                        onPressed: () {
                          final index = lines.indexOf(l);
                          if (index < 0) return;
                          final current = lines;
                          lines.removeAt(index);
                          update();
                          notify(
                            c,
                            'Item removed.',
                            showUndo: true,
                            onUndo: () {
                              if (!mounted ||
                                  submitted ||
                                  !identical(current, lines) ||
                                  lines.contains(l)) {
                                return;
                              }
                              lines.insert(index.clamp(0, lines.length), l);
                              update();
                            },
                          );
                        },
                        icon: art(c, 16),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: field('Qty', l['qty'], (v) {
                            l['qty'] = v;
                            update();
                          }, numeric: true),
                        ),
                        gap,
                        Expanded(
                          flex: 2,
                          child: field('Rate (₹)', l['rate'], (v) {
                            l['rate'] = v;
                            update();
                          }, numeric: true),
                        ),
                        gap,
                        Column(
                          children: [
                            small(c, 'Amount'),
                            Text(money(amount(l)), style: bold),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          Panel(
            child: Column(
              children: [
                field('Discount (₹)', d['discount'], (v) {
                  d['discount'] = v;
                  update();
                }, numeric: true),
                if (!editing) ...[
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Payment status', style: bold),
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final status in ['Pending', 'Partial', 'Paid'])
                        ChoiceChip(
                          showCheckmark: false,
                          label: Text(status),
                          selected: mode == status,
                          onSelected: (_) {
                            d['paymentMode'] = status;
                            if (status == 'Pending') d['advance'] = '0';
                            if (status == 'Partial' && d['advance'] == '0') {
                              d['advance'] = '';
                            }
                            update();
                          },
                        ),
                    ],
                  ),
                  if (mode == 'Partial')
                    field('Advance received (₹)', d['advance'], (v) {
                      d['advance'] = v;
                      update();
                    }, numeric: true),
                  if (mode == 'Paid' && totals != null)
                    Text('Received ${money(totals['total'])}'),
                  if (mode != 'Pending')
                    select('Method', d['method'], methods, (v) {
                      d['method'] = v;
                      update();
                    }),
                ] else
                  Text('Received ${money(widget.source!['received'])}'),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Panel(
          radius: 22,
          padding: 16,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              pair(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    small(c, 'TOTAL AMOUNT'),
                    Text(
                      totals == null
                          ? error ?? 'Check amounts'
                          : 'Balance due ${money(totals['due'])}',
                      style: TextStyle(
                        color: totals?['due'] == 0
                            ? c.colors.success
                            : c.colors.error,
                      ),
                    ),
                  ],
                ),
                Text(
                  money(totals?['total'] ?? 0),
                  style: title.copyWith(fontSize: 24),
                ),
              ),
              gap,
              FilledButton(
                onPressed: submit,
                child: Text(editing ? 'Save changes' : 'Generate bill'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const methods = ['Cash', 'UPI', 'Bank transfer', 'Card', 'Other'];
void pay(BuildContext c, Data bill) {
  final b = c.read<Book>();
  String amount = decimal(bill['due']),
      method = 'Cash',
      note = '',
      day = date();
  form(
    c,
    'Record payment',
    (ctx, refresh) => [
      Text('Outstanding ${money(bill['due'])}'),
      field('Amount (₹)', amount, (v) => amount = v, numeric: true),
      select('Method', method, methods, (v) => method = v),
      dateField(ctx, 'Payment date', day, (v) {
        day = v;
        refresh();
      }),
      field('Reference or private note', note, (v) => note = v),
    ],
    () {
      final n = paise(amount);
      b.save(
        'bills/${bill['id']}',
        BillCalculator.payment(bill, n),
        payment: {'amount': n, 'method': method, 'note': note, 'date': day},
      );
      notify(c, 'Payment recorded.', type: ToastType.success);
    },
  );
}
