part of '../../app.dart';

class Catalog extends StatefulWidget {
  final bool customers;
  const Catalog({super.key, this.customers = false});
  @override
  State<Catalog> createState() => _CatalogState();
}

class _CatalogState extends State<Catalog> {
  String query = '', category = 'All';
  bool archived = false;
  @override
  Widget build(BuildContext c) {
    final b = c.watch<Book>(), people = widget.customers;
    final rows =
        b
            .list(people ? 'customers' : 'items', archived: true)
            .where(
              (r) =>
                  (r['archived'] == true) == archived &&
                  (category == 'All' || r['category'] == category) &&
                  '${r['name']} ${r['phone']}'.toLowerCase().contains(query),
            )
            .toList()
          ..sort((a, b) => a['name'].compareTo(b['name']));
    final add = FilledButton.icon(
      onPressed: () => editEntry(c, people),
      icon: art(c, 21, original: true),
      label: Text(people ? 'Add' : 'Add item'),
    );
    final body = ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(16),
      itemCount: rows.length + 1,
      itemBuilder: (ctx, i) {
        if (i == 0) {
          return Column(
            children: [
              if (!people) head(c, 'Items & rates', action: add),
              Row(
                children: [
                  Expanded(
                    child: search(
                      c,
                      people ? 'Name or phone' : 'Search English or മലയാളം…',
                      (v) => setState(() => query = v.toLowerCase()),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Filter',
                    icon: art(c, 32),
                    onSelected: (v) => setState(() {
                      if (v == 'Archived') {
                        archived = !archived;
                      } else {
                        category = v;
                      }
                    }),
                    itemBuilder: (_) => [
                      for (final v in [
                        'All',
                        if (!people) ...options(b, 'categories'),
                        'Archived',
                      ])
                        CheckedPopupMenuItem(
                          value: v,
                          checked: v == 'Archived' ? archived : category == v,
                          child: Text(v),
                        ),
                    ],
                  ),
                ],
              ),
              if (archived) const Text('Archived'),
              gap,
              if (rows.isEmpty)
                empty('No matches. Add a record or change filters.'),
            ],
          );
        }
        final r = rows[i - 1];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Panel(
            tap: () => editEntry(c, people, r),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r['name'], style: bold),
                      small(c, people ? r['phone'] : 'per ${r['unit']}'),
                    ],
                  ),
                ),
                if (!people) Text(money(r['rate']), style: bold),
                gap,
                CircleAvatar(
                  radius: 18,
                  backgroundColor: c.colors.background,
                  child: art(c, 22),
                ),
              ],
            ),
          ),
        );
      },
    );
    return people
        ? Scaffold(
            appBar: AppBar(
              title: const Text('Customers'),
              actions: [
                Padding(padding: const EdgeInsets.only(right: 16), child: add),
              ],
            ),
            body: body,
          )
        : body;
  }
}

Future<void> editEntry(BuildContext c, bool people, [Data? old]) async {
  final b = c.read<Book>();
  final collection = people ? 'customers' : 'items';
  final row = <String, dynamic>{
    'name': '',
    'phone': '',
    'unit': options(b, 'units').first,
    'category': 'Other',
    ...?old,
  };
  String rate = old == null || people ? '' : decimal(old['rate']);
  await form(
    c,
    '${old == null ? 'Add' : 'Edit'} ${people ? 'customer' : 'item'}',
    (ctx, refresh) => [
      field('Name', row['name'], (v) => row['name'] = v.trim()),
      if (people)
        field('Phone', row['phone'], (v) => row['phone'] = v.trim())
      else ...[
        field('Rate (₹)', rate, (v) => rate = v, numeric: true),
        for (final pair in [
          ('Category', 'category', 'categories'),
          ('Unit', 'unit', 'units'),
        ])
          select(
            pair.$1,
            row[pair.$2],
            options(b, pair.$3),
            (v) => row[pair.$2] = v,
          ),
      ],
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
      require(row['name'] != '', 'Name is required.');
      if (!people) row['rate'] = paise(rate);
      b.save('$collection/${row['id'] ?? uid()}', row);
      notify(
        c,
        people ? 'Customer saved.' : 'Item saved.',
        type: ToastType.success,
      );
    },
  );
}
