part of '../../app.dart';

Color swatch(String hex) => Color(int.parse('FF$hex', radix: 16));
bool hexValid(String s) => RegExp(r'^[A-Fa-f0-9]{6}$').hasMatch(s);
void labelEditor(BuildContext c, [Data? old]) {
  final b = c.read<Book>();
  final row = {'name': '', 'color': '4E3EE8', ...?old};
  form(
    c,
    'Note label',
    (ctx, refresh) => [
      field('Label', row['name'], (v) => row['name'] = v.trim()),
      colorField(ctx, 'Colour', row['color'], (v) {
        row['color'] = v;
        refresh();
      }),
      if (old != null)
        SwitchListTile(
          value: row['archived'] == true,
          onChanged: (v) {
            row['archived'] = v;
            refresh();
          },
          title: const Text('Archive'),
        ),
    ],
    () {
      require(
        row['name'] != '' && hexValid(row['color']),
        'Check name and colour.',
      );
      b.save('note_labels/${row['id'] ?? uid()}', row);
    },
  );
}

void editNote(BuildContext c, [Data? old]) {
  final b = c.read<Book>();
  final r = <String, dynamic>{'text': '', ...?old};
  form(
    c,
    'Private note',
    (ctx, refresh) => [
      field('Note', r['text'], (v) => r['text'] = v.trim(), lines: 3),
      for (final type in ['bills', 'customers', 'note_labels'])
        select(
          {
            'bills': 'Bill',
            'customers': 'Customer',
            'note_labels': 'Label',
          }[type]!,
          r[type] ?? 'none',
          ['none', ...b.list(type).map<String>((e) => e['id'])],
          (v) {
            r[type] = v == 'none' ? null : v;
            refresh();
          },
          display: (id) {
            final link = b.rows['$type/$id'];
            return link == null
                ? 'None'
                : '${link['number'] ?? ''} ${link['name']}';
          },
        ),
      pair(
        dateField(ctx, 'Follow up', r['follow'], (v) {
          r['follow'] = v;
          refresh();
        }),
        IconButton(
          onPressed: () {
            r['follow'] = null;
            r['notify'] = false;
            refresh();
          },
          icon: art(ctx, 16),
        ),
      ),
      pair(
        timeField(ctx, 'Follow up time', r['followTime'], (v) {
          r['followTime'] = v;
          refresh();
        }),
        IconButton(
          onPressed: () {
            r['followTime'] = null;
            refresh();
          },
          icon: art(ctx, 16),
        ),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: r['notify'] == true,
        onChanged: (v) {
          if (v && r['follow'] == null) {
            final now = DateTime.now();
            final today = LocalNotifications.when(date(now), r['followTime'])!;
            r['follow'] = date(
              today.isAfter(now)
                  ? today
                  : DateTime(now.year, now.month, now.day + 1),
            );
          }
          r['notify'] = v;
          refresh();
        },
        title: const Text('Local notification'),
        subtitle: r['notify'] == true && r['follow'] != null
            ? Text(
                '${pretty(r['follow'])} · ${prettyTime(r['followTime'] ?? '09:00')}',
              )
            : null,
      ),
      if (old != null)
        SwitchListTile(
          value: r['archived'] == true,
          onChanged: (v) {
            r['archived'] = v;
            refresh();
          },
          title: const Text('Archive'),
        ),
    ],
    () {
      require(r['text'] != '', 'Write a note first.');
      final active = r['notify'] == true && r['archived'] != true;
      if (active) {
        require(
          LocalNotifications.when(
                r['follow'],
                r['followTime'],
              )?.isAfter(DateTime.now()) ==
              true,
          'Choose a future date and time or turn off the reminder.',
        );
      }
      final id = (r['id'] as String?) ?? uid();
      b.save('notes/$id', r);
      notify(
        c,
        r['archived'] == true ? 'Note archived.' : 'Note saved.',
        type: ToastType.success,
      );
      if (active || old?['notify'] == true) {
        unawaited(
          LocalNotifications.syncNote(id, r, interactive: true).then((message) {
            if (c.mounted && b.authorized && message != null) {
              notify(
                c,
                message,
                type: message == LocalNotifications.scheduledMessage
                    ? ToastType.success
                    : ToastType.warning,
                action: message != LocalNotifications.approximateMessage
                    ? null
                    : SnackBarAction(
                        label: 'Allow',
                        textColor: Colors.white,
                        onPressed: () async {
                          final exact =
                              await LocalNotifications.requestPreciseTiming();
                          if (!c.mounted || !b.authorized) return;
                          if (exact) b.restoreReminders();
                          notify(
                            c,
                            exact
                                ? 'Precise reminders enabled.'
                                : 'Reminder timing remains approximate.',
                            type: exact ? ToastType.success : ToastType.info,
                          );
                        },
                      ),
              );
            }
          }),
        );
      }
    },
  );
}

class Notes extends StatefulWidget {
  const Notes({super.key});
  @override
  State<Notes> createState() => _NotesState();
}

class _NotesState extends State<Notes> {
  String query = '', label = 'All';
  @override
  Widget build(BuildContext c) {
    final b = c.watch<Book>();
    final labels = b.list('note_labels');
    final notes =
        b
            .list('notes', archived: true)
            .where(
              (r) =>
                  (label == 'Archived') == (r['archived'] == true) &&
                  (label == 'All' ||
                      label == 'Archived' ||
                      r['note_labels'] == label) &&
                  '${r['text']} ${b.rows['customers/${r['customers']}']?['name']} ${b.rows['bills/${r['bills']}']?['name']}'
                      .toLowerCase()
                      .contains(query),
            )
            .toList()
          ..sort((a, b) => (a['follow'] ?? 'z').compareTo(b['follow'] ?? 'z'));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        head(
          c,
          'Notes & payments',
          action: PopupMenuButton<String>(
            onSelected: (id) => labelEditor(c, b.rows['note_labels/$id']),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'new', child: Text('Add label')),
              for (final l in labels)
                PopupMenuItem(value: l['id'], child: Text(l['name'])),
            ],
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Edit labels'),
            ),
          ),
        ),
        Panel(
          child: Row(
            children: [
              art(c, 30),
              gap,
              const Expanded(
                child: Text('Private to admins · never printed on receipts.'),
              ),
            ],
          ),
        ),
        gap,
        pair(
          search(
            c,
            'Search notes',
            (v) => setState(() => query = v.toLowerCase()),
          ),
          IconButton.filled(
            onPressed: () => editNote(c),
            tooltip: 'Add note',
            icon: art(c, 21, original: true),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 5,
            children: [
              for (final id in [
                'All',
                ...labels.map((l) => l['id']),
                'Archived',
              ])
                ChoiceChip(
                  label: Text(b.rows['note_labels/$id']?['name'] ?? id),
                  selected: label == id,
                  onSelected: (_) => setState(() => label = id),
                ),
            ],
          ),
        ),
        gap,
        if (notes.isEmpty) empty('No notes here'),
        for (final r in notes)
          Builder(
            builder: (_) {
              final bill = b.rows['bills/${r['bills']}'],
                  person = b.rows['customers/${r['customers']}'],
                  tag = b.rows['note_labels/${r['note_labels']}'];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Panel(
                  tap: () => editNote(c, r),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      pair(
                        Text(
                          bill?['name'] ?? person?['name'] ?? 'Note',
                          style: bold,
                        ),
                        tag == null
                            ? const SizedBox.shrink()
                            : Chip(
                                avatar: CircleAvatar(
                                  backgroundColor: swatch(tag['color']),
                                ),
                                label: Text(tag['name']),
                              ),
                      ),
                      if (bill != null)
                        small(
                          c,
                          '${bill['number'] ?? 'Draft'} · ${pretty(bill['date'])}',
                        ),
                      if (r['follow'] != null)
                        small(
                          c,
                          "Follow up ${pretty(r['follow'])}${r['notify'] == true ? ' · ${prettyTime(r['followTime'] ?? '09:00')}' : ''}",
                        ),
                      gap,
                      Text(r['text']),
                      if (bill != null && bill['cancelled'] != true) ...[
                        const Divider(),
                        pair(
                          Text(
                            'Received ${money(bill['received'])} · ${money(bill['due'])} due',
                          ),
                          bill['due'] > 0
                              ? FilledButton(
                                  onPressed: () => pay(c, bill),
                                  child: const Text('Record payment'),
                                )
                              : const Text('Settled'),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
