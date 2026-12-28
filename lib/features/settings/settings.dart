part of '../../app.dart';

Widget themePicker(BuildContext c, Book b) => select(
  'Theme',
  b.rows['prefs/theme']?['mode'] ?? 'system',
  ['light', 'dark', 'system'],
  (v) => b.local('prefs/theme', {'mode': v}),
);

class Menu extends StatelessWidget {
  const Menu({super.key});
  @override
  Widget build(BuildContext c) {
    final b = c.watch<Book>();
    return Drawer(
      width: 300,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            pair(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Menu', style: title),
                  small(c, b.business['name']),
                ],
              ),
              IconButton(onPressed: () => Navigator.pop(c), icon: art(c, 33)),
            ),
            gap,
            Panel(
              padding: 2,
              tap: () {
                Scaffold.of(c).closeDrawer();
                push(c, const SettingsPage());
              },
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                leading: art(c, 34),
                title: Text(
                  b.email ?? 'Admin',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: small(c, 'Admin'),
                trailing: art(c, 35),
              ),
            ),
            const SizedBox(height: 18),
            small(c, 'Preferences'),
            const SizedBox(height: 10),
            Row(
              children: [
                const SizedBox(width: 4),
                art(c, 36),
                const SizedBox(width: 14),
                Expanded(child: themePicker(c, b)),
              ],
            ),
            const SizedBox(height: 4),
            for (final item in [
              (
                'Customers',
                Icons.people_outline,
                const Catalog(customers: true),
              ),
              ('Settings', Icons.settings_outlined, const SettingsPage()),
            ])
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Icon(item.$2, color: c.colors.textPrimary),
                title: Text(item.$1),
                trailing: art(c, 37),
                onTap: () {
                  Scaffold.of(c).closeDrawer();
                  push(c, item.$3);
                },
              ),
            const Divider(height: 24),
            small(c, 'Support'),
            const SizedBox(height: 4),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: art(c, 38),
              title: const Text('Help & support'),
              onTap: () => showDialog<void>(
                context: c,
                builder: (_) => const AlertDialog(
                  title: Text('Billing help'),
                  content: Text(
                    'Add items, then choose New bill. Drafts stay on this device. Open a receipt to record payments. Check Settings for pending sync and conflicts.',
                  ),
                ),
              ),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: art(c, 39),
              title: const Text('About'),
              onTap: () => showAboutDialog(
                context: c,
                applicationName: 'Billoraft by Mikhael Events',
                applicationVersion: '1.0.0',
                applicationIcon: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset('assets/icon.png', width: 40, height: 40),
                ),
              ),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: Icon(Icons.logout, color: c.colors.error),
              title: Text('Log out', style: TextStyle(color: c.colors.error)),
              onTap: () => logOut(c),
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsState();
}

class _SettingsState extends State<SettingsPage> {
  late Data d;
  @override
  void initState() {
    super.initState();
    d = context.read<Book>().business;
  }

  @override
  Widget build(BuildContext c) {
    final b = c.watch<Book>();
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          themePicker(c, b),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.offline
                      ? 'Offline · retrying'
                      : '${b.pending.length} changes waiting',
                  style: bold,
                ),
                Text(
                  'Sheets · ${b.rows['settings/sheets']?['status'] ?? 'Not configured'}',
                ),
                TextButton(onPressed: b.flush, child: const Text('Retry sync')),
                for (final p in b.conflicts)
                  ListTile(
                    title: Text('Conflict · ${b.rows[p]?['name'] ?? p}'),
                    subtitle: Text(
                      '${b.rows[p]?['_payment'] ?? b.rows[p]?['text'] ?? 'Local edits pending'}',
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        if (await confirm(
                          c,
                          'Discard this local change and reload the server version?',
                        )) {
                          try {
                            await b.discard(p);
                          } catch (_) {
                            if (c.mounted) {
                              notify(
                                c,
                                'Reconnect to resolve.',
                                type: ToastType.warning,
                              );
                            }
                          }
                        }
                      },
                      child: const Text('Reload'),
                    ),
                  ),
              ],
            ),
          ),
          gap,
          Panel(
            child: Column(
              children: [
                if (d['logo'] != null)
                  Image.memory(base64Decode(d['logo']), height: 65),
                TextButton(
                  onPressed: () async {
                    final image = await ImagePicker().pickImage(
                      source: ImageSource.gallery,
                      maxWidth: 320,
                      maxHeight: 320,
                      imageQuality: 85,
                    );
                    if (image != null) {
                      final bytes = await image.readAsBytes();
                      if (!c.mounted) return;
                      if (bytes.length > 240000) {
                        notify(
                          c,
                          'Choose a smaller logo',
                          type: ToastType.warning,
                        );
                        return;
                      }
                      setState(() => d['logo'] = base64Encode(bytes));
                    }
                  },
                  child: const Text('Choose logo'),
                ),
                if (d['logo'] != null)
                  TextButton(
                    onPressed: () => setState(() => d.remove('logo')),
                    child: const Text('Remove logo'),
                  ),
                for (final k in [
                  'name',
                  'address',
                  'phone',
                  'footer',
                  'prefix',
                  'categories',
                  'units',
                  'Paid',
                  'PaidColor',
                  'Pending',
                  'PendingColor',
                  'Partial',
                  'PartialColor',
                ])
                  if (k.endsWith('Color'))
                    colorField(c, k, d[k], (v) => setState(() => d[k] = v))
                  else
                    field(k, d[k], (v) => d[k] = v.trim()),
                FilledButton(
                  onPressed: () {
                    try {
                      require(
                        RegExp(r'^[A-Za-z0-9_-]{1,16}$').hasMatch(d['prefix']),
                        'Use a short alphanumeric prefix.',
                      );
                      for (final k in ['Paid', 'Partial', 'Pending']) {
                        require(
                          hexValid(d['${k}Color']) && d[k] != '',
                          'Check status labels and colours.',
                        );
                      }
                      for (final k in [
                        'name',
                        'phone',
                        'categories',
                        'units',
                      ]) {
                        require(
                          d[k].replaceAll(',', '').trim() != '',
                          'Check $k.',
                        );
                      }
                      b.save('settings/business', d);
                      d = b.business;
                      notify(
                        c,
                        'Settings saved locally.',
                        type: ToastType.success,
                      );
                    } on FormatException catch (e) {
                      notify(c, e.message, type: ToastType.failure);
                    }
                  },
                  child: const Text('Save business settings'),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => labelEditor(c),
            child: const Text('Add note label'),
          ),
          TextButton(onPressed: () => logOut(c), child: const Text('Log out')),
        ],
      ),
    );
  }
}
