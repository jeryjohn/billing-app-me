part of '../../app.dart';

int sum(Iterable<Data> rows, String key) =>
    rows.fold<int>(0, (n, r) => n + (r[key] as int));

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  String query = '', filter = 'By date';
  DateTime month = DateTime.now();
  int limit = 30;
  @override
  Widget build(BuildContext c) {
    final b = c.watch<Book>(), tabs = AutoTabsRouter.of(c);
    final all = b.bills;
    final current = all
        .where(
          (r) =>
              r['date'].startsWith(date(month).substring(0, 7)) &&
              r['cancelled'] != true,
        )
        .toList();
    final monthly = {
      for (final status in ['Paid', 'Pending', 'Partial'])
        status: current.where((r) => r['status'] == status).length,
    };
    Widget shortcut(String status, String label, Color color) => InkWell(
      onTap: () => setState(() {
        filter = 'Month · $status';
        limit = 30;
      }),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontWeight: filter == 'Month · $status' ? FontWeight.bold : null,
          ),
        ),
      ),
    );
    final upcoming =
        all
            .where(
              (r) =>
                  r['event'] != null &&
                  r['event'].compareTo(date()) >= 0 &&
                  r['cancelled'] != true,
            )
            .toList()
          ..sort((a, b) => a['event'].compareTo(b['event']));
    final rows = all
        .where(
          (r) =>
              '${r['name']} ${r['number']}'.toLowerCase().contains(query) &&
              switch (filter) {
                'Due' => r['due'] > 0 && r['cancelled'] != true,
                'Partial' ||
                'Pending' => r['status'] == filter && r['cancelled'] != true,
                'Paid' => r['due'] == 0 && r['cancelled'] != true,
                'Cancelled' => r['cancelled'] == true,
                'Month' => current.contains(r),
                'Month · Due' => current.contains(r) && r['due'] > 0,
                'Month · Pending' || 'Month · Paid' || 'Month · Partial' =>
                  current.contains(r) && filter == "Month · ${r['status']}",
                _ => true,
              },
        )
        .toList();
    final shown = rows.take(limit).toList();
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: shown.length + 2,
      itemBuilder: (ctx, i) {
        if (i == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  menuButton(c),
                  gap,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        small(c, b.business['address']),
                        Text(b.business['name'], style: title),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Settings',
                    icon: art(c, 40),
                    onPressed: () => push(c, const SettingsPage()),
                  ),
                ],
              ),
              gap,
              Panel(
                radius: 20,
                padding: 16,
                child: Column(
                  children: [
                    pair(
                      small(c, 'TOTAL BILLING'),
                      TextButton(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: c,
                            initialDate: month,
                            firstDate: DateTime(1900),
                            lastDate: DateTime(2200),
                          );
                          if (d != null && mounted) setState(() => month = d);
                        },
                        child: Text(DateFormat('MMM, yyyy').format(month)),
                      ),
                    ),
                    pair(
                      Text(
                        money(sum(current, 'total')),
                        style: title.copyWith(fontSize: 24),
                      ),
                      shortcut(
                        'Due',
                        '${money(sum(current, 'due'))} due',
                        c.colors.error,
                      ),
                    ),
                    const Divider(height: 16),
                    Wrap(
                      spacing: 10,
                      children: [
                        shortcut(
                          'Paid',
                          "${monthly['Paid']} settled",
                          c.colors.success,
                        ),
                        shortcut(
                          'Pending',
                          "${monthly['Pending']} pending",
                          c.colors.error,
                        ),
                        shortcut(
                          'Partial',
                          "${monthly['Partial']} partial",
                          Theme.of(c).colorScheme.primary,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          child: small(c, '${current.length} bills'),
                        ),
                      ],
                    ),
                    pair(
                      small(c, 'Received'),
                      small(c, money(sum(current, 'received'))),
                    ),
                  ],
                ),
              ),
              gap,
              Row(
                spacing: 8,
                children: [
                  for (int j = 0; j < 4; j++)
                    Expanded(
                      child: Panel(
                        padding: 8,
                        tap: () => j == 0 ? newBill(c) : tabs.setActiveIndex(j),
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: [
                                const Color(0xffeceafe),
                                const Color(0xffe6f7ee),
                                const Color(0xfffef3c7),
                                const Color(0xffe0f2fe),
                              ][j],
                              child: art(c, j + 1, original: true),
                            ),
                            Text(
                              j == 0 ? 'New bill' : tabNames[j],
                              style: bold.copyWith(fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              gap,
              if (upcoming.isNotEmpty)
                TextButton(
                  onPressed: () => receipt(c, upcoming.first),
                  child: Text(
                    'Next event · ${pretty(upcoming.first['event'])} · ${upcoming.first['name']}',
                  ),
                ),
              pair(
                const Text('Bill book', style: title),
                PopupMenuButton<String>(
                  onSelected: (v) => setState(() {
                    filter = v;
                    limit = 30;
                  }),
                  itemBuilder: (_) => [
                    for (final v in [
                      'By date',
                      'Month',
                      'Due',
                      'Pending',
                      'Partial',
                      'Paid',
                      'Cancelled',
                    ])
                      PopupMenuItem(value: v, child: Text(v)),
                  ],
                  child: Chip(
                    backgroundColor: AppTheme.light.primary,
                    label: Row(
                      children: [
                        Text(
                          filter,
                          style: const TextStyle(color: Colors.white),
                        ),
                        art(c, 5, original: true),
                      ],
                    ),
                  ),
                ),
              ),
              search(
                c,
                'Search customer or bill no…',
                (v) => setState(() => query = v.toLowerCase()),
              ),
              gap,
              if (rows.isEmpty) empty('No bills found'),
            ],
          );
        }
        if (i > shown.length) {
          return rows.length > limit
              ? TextButton(
                  onPressed: () => setState(() => limit += 30),
                  child: const Text('Show more'),
                )
              : gap;
        }
        final row = shown[i - 1];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (i == 1 || row['date'] != shown[i - 2]['date'])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: small(c, pretty(row['date']).toUpperCase()),
              ),
            billTile(c, row),
          ],
        );
      },
    );
  }
}

Widget billTile(BuildContext c, Data r, {bool calendar = false}) {
  final b = c.watch<Book>().business;
  final paid = r['due'] == 0, cancel = r['cancelled'] == true;
  final color = Color(int.parse('FF${b['${r['status']}Color']}', radix: 16));
  final label = cancel
      ? 'Cancelled'
      : r['_state'] != 'clean'
      ? 'Sync needed'
      : b[r['status']];
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Panel(
      tap: () => receipt(c, r),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: paid ? const Color(0xffe6f7ee) : const Color(0xffeceafe),
              borderRadius: BorderRadius.circular(12),
            ),
            child: art(c, (calendar ? 27 : 7) + (paid ? 1 : 0), original: true),
          ),
          gap,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 4,
                  children: [
                    Text(r['name'], style: bold),
                    if (!calendar || cancel)
                      InkWell(
                        onTap: !cancel && !paid && r['_state'] == 'clean'
                            ? () => pay(c, r)
                            : null,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Color.lerp(Colors.white, color, .13),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              color: Color.lerp(color, Colors.black, .25),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                small(c, r['number'] ?? 'Draft'),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(money(r['total']), style: bold),
              if (!cancel)
                Text(
                  paid ? 'Settled' : '${money(r['due'])} due',
                  style: TextStyle(
                    fontSize: 12,
                    color: paid ? c.colors.success : c.colors.error,
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
