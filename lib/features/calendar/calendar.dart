part of '../../app.dart';

class Calendar extends StatefulWidget {
  const Calendar({super.key});
  @override
  State<Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<Calendar> {
  DateTime day = DateTime.now();
  bool events = false;
  @override
  Widget build(BuildContext c) {
    final first = DateTime(day.year, day.month), offset = first.weekday % 7;
    final days = DateUtils.getDaysInMonth(day.year, day.month);
    final groups = <String, List<Data>>{};
    for (final r in c.watch<Book>().bills) {
      final String? key = r[events ? 'event' : 'date'];
      if (key != null && r['cancelled'] != true) {
        (groups[key] ??= []).add(r);
      }
    }
    final rows = groups[date(day)] ?? <Data>[];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        head(
          c,
          'Calendar',
          brand: false,
          action: Row(
            children: [
              for (int i in [-1, 1])
                IconButton(
                  tooltip: i < 0 ? 'Previous month' : 'Next month',
                  icon: art(c, i < 0 ? 25 : 26),
                  onPressed: () =>
                      setState(() => day = DateTime(day.year, day.month + i)),
                ),
            ],
          ),
        ),
        pair(
          Text(DateFormat('MMMM yyyy').format(day), style: title),
          TextButton(
            onPressed: () => setState(() => events = !events),
            child: Text(events ? 'Event dates' : 'Bill dates'),
          ),
        ),
        gap,
        Panel(
          radius: 20,
          child: Table(
            children: [
              TableRow(
                children: [
                  for (final v in [
                    'SUN',
                    'MON',
                    'TUE',
                    'WED',
                    'THU',
                    'FRI',
                    'SAT',
                  ])
                    Center(child: small(c, v)),
                ],
              ),
              for (int i = 0; i < days + offset; i += 7)
                TableRow(
                  children: [
                    for (int j = i - offset + 1; j <= i - offset + 7; j++)
                      if (j < 1 || j > days)
                        const SizedBox.shrink()
                      else
                        Builder(
                          builder: (_) {
                            final d = DateTime(day.year, day.month, j),
                                selected = j == day.day;
                            final color = selected
                                ? Theme.of(c).colorScheme.onPrimary
                                : c.colors.primary;
                            return InkWell(
                              onTap: () => setState(() => day = d),
                              child: Container(
                                height: 44,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: selected ? c.colors.primary : null,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '$j',
                                      style: TextStyle(
                                        fontFamily: 'Mono',
                                        fontSize: 12,
                                        color: selected ? color : null,
                                      ),
                                    ),
                                    CircleAvatar(
                                      radius: 3,
                                      backgroundColor:
                                          groups.containsKey(date(d))
                                          ? color
                                          : Colors.transparent,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                  ],
                ),
            ],
          ),
        ),
        gap,
        pair(
          small(c, DateFormat('EEEE dd MMM, yyyy').format(day).toUpperCase()),
          small(c, '${rows.length} ${rows.length == 1 ? 'bill' : 'bills'}'),
        ),
        gap,
        pair(
          Text('Billed ${money(sum(rows, 'total'))}'),
          Text('${money(sum(rows, 'due'))} due'),
        ),
        gap,
        if (rows.isEmpty) empty('No bookings on this day'),
        for (final r in rows) billTile(c, r, calendar: true),
      ],
    );
  }
}
