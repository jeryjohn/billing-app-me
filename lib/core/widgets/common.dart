part of '../../app.dart';

const gap = SizedBox(height: 12, width: 10);
const bold = TextStyle(fontWeight: FontWeight.bold, fontSize: 15);
const title = TextStyle(
  fontFamily: 'Archivo',
  fontWeight: FontWeight.bold,
  fontSize: 18,
);
Widget art(
  BuildContext c,
  int id, {
  bool selected = false,
  bool original = false,
}) => SvgPicture.asset(
  'assets/$id.svg',
  colorFilter: original || Theme.of(c).brightness == Brightness.light
      ? null
      : ColorFilter.mode(
          selected ? c.colors.primary : c.colors.textPrimary,
          BlendMode.srcIn,
        ),
);
Widget small(BuildContext c, String text) => Text(
  text,
  style: TextStyle(
    fontSize: 12,
    color: c.colors.textSecondary,
    fontWeight: FontWeight.w600,
  ),
);

class Panel extends StatelessWidget {
  final Widget child;
  final double radius, padding;
  final VoidCallback? tap;
  const Panel({
    super.key,
    required this.child,
    this.radius = 16,
    this.padding = 12,
    this.tap,
  });
  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: context.colors.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: tap,
      child: Padding(padding: EdgeInsets.all(padding), child: child),
    ),
  );
}

Widget pair(Widget a, Widget b) => Row(
  children: [
    Expanded(child: a),
    const SizedBox(width: 6),
    b,
  ],
);
Widget head(BuildContext c, String text, {Widget? action, bool brand = true}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          menuButton(c),
          gap,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (brand) small(c, c.watch<Book>().business['name']),
                Text(text, style: title),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
Widget menuButton(BuildContext c) => IconButton.filledTonal(
  tooltip: 'Menu',
  style: IconButton.styleFrom(backgroundColor: c.colors.surface),
  onPressed: () => Scaffold.of(c).openDrawer(),
  icon: art(c, 0),
);
Widget search(BuildContext c, String hint, ValueChanged<String> change) =>
    TextField(
      onChanged: change,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Center(widthFactor: 1, heightFactor: 1, child: art(c, 6)),
        fillColor: c.colors.surface,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(32),
          borderSide: BorderSide(color: c.colors.border),
        ),
      ),
    );
Widget field(
  String label,
  String value,
  ValueChanged<String> change, {
  bool numeric = false,
  Key? key,
  int lines = 1,
}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 7),
  child: TextFormField(
    key: key,
    initialValue: value,
    maxLines: lines,
    onChanged: change,
    keyboardType: numeric
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    decoration: InputDecoration(labelText: label),
  ),
);
Widget select(
  String label,
  String? value,
  Iterable<String> choices,
  ValueChanged<String> change, {
  String Function(String)? display,
}) {
  final values = {...choices, ?value};
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: DropdownButtonFormField<String>(
      decoration: InputDecoration(labelText: label),
      isExpanded: true,
      initialValue: value,
      items: [
        for (final v in values)
          DropdownMenuItem(
            value: v,
            child: Text(display?.call(v) ?? v, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) {
        if (v != null) change(v);
      },
    ),
  );
}

Widget dateField(
  BuildContext c,
  String label,
  String? value,
  ValueChanged<String> change,
) => ListTile(
  contentPadding: EdgeInsets.zero,
  title: small(c, label),
  subtitle: Text(value == null ? 'Select date' : pretty(value), style: bold),
  trailing: art(c, 12),
  onTap: () async {
    final d = await showDatePicker(
      context: c,
      initialDate: value == null ? DateTime.now() : DateTime.parse(value),
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (d != null && c.mounted) change(date(d));
  },
);

String prettyTime(String hhmm) {
  final parts = hhmm.split(':');
  final h = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 9;
  final m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
  return DateFormat('h:mm a').format(DateTime(2000, 1, 1, h, m));
}

Widget timeField(
  BuildContext c,
  String label,
  String? value,
  ValueChanged<String> change,
) => ListTile(
  contentPadding: EdgeInsets.zero,
  title: small(c, label),
  subtitle: Text(
    value == null ? 'Select time' : prettyTime(value),
    style: bold,
  ),
  trailing: const Icon(Icons.access_time),
  onTap: () async {
    final now = DateTime.now();
    final parts = value?.split(':');
    final initial = DateTime(
      now.year,
      now.month,
      now.day,
      parts != null && parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 9) : 9,
      parts != null && parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );
    var picked = initial;
    await showModalBottomSheet<void>(
      context: c,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label, style: title),
            gap,
            SizedBox(
              height: 200,
              child: CupertinoTheme(
                data: CupertinoThemeData(
                  brightness: Theme.of(ctx).brightness,
                ),
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.time,
                  use24hFormat: false,
                  initialDateTime: initial,
                  onDateTimeChanged: (dt) => picked = dt,
                ),
              ),
            ),
            gap,
            FilledButton(
              onPressed: () {
                final hh = picked.hour.toString().padLeft(2, '0');
                final mm = picked.minute.toString().padLeft(2, '0');
                change('$hh:$mm');
                Navigator.pop(ctx);
              },
              child: const Text('Set time'),
            ),
          ],
        ),
      ),
    );
  },
);

const _palette = <String>[
  '13503C',
  '1B7A43',
  '2E7D32',
  '00796B',
  '0277BD',
  '1565C0',
  '4E3EE8',
  '6241BF',
  '7B1FA2',
  'AD1457',
  'C62828',
  'D84315',
  'A15A00',
  'EF6C00',
  'F9A825',
  '455A64',
];

String _hexRgb(Color color) =>
    (color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

Widget colorField(
  BuildContext c,
  String label,
  String value,
  ValueChanged<String> change,
) {
  final current = hexValid(value) ? swatch(value) : c.colors.primary;
  final displayHex = hexValid(value) ? value.toUpperCase() : _hexRgb(current);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _pickColor(c, label, displayHex, change),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.palette_outlined),
        ),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: current,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: c.colors.border),
              ),
            ),
            const SizedBox(width: 10),
            Text('#$displayHex', style: bold),
          ],
        ),
      ),
    ),
  );
}

Future<void> _pickColor(
  BuildContext c,
  String label,
  String initialHex,
  ValueChanged<String> change,
) async {
  var selected = hexValid(initialHex) ? swatch(initialHex) : c.colors.primary;
  await showModalBottomSheet<void>(
    context: c,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final hex = _hexRgb(selected);
        final onSwatch =
            selected.computeLuminance() > 0.45 ? Colors.black : Colors.white;
        final r = (selected.r * 255).round();
        final g = (selected.g * 255).round();
        final b = (selected.b * 255).round();
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: title),
              gap,
              Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ctx.colors.border),
                ),
                child: Text(
                  '#$hex',
                  style: bold.copyWith(color: onSwatch),
                ),
              ),
              gap,
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final item in _palette)
                    InkWell(
                      key: ValueKey('color_$item'),
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => set(() => selected = swatch(item)),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: swatch(item),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: hex == item
                                ? ctx.colors.textPrimary
                                : ctx.colors.border,
                            width: hex == item ? 2.5 : 1,
                          ),
                        ),
                        child: hex == item
                            ? Icon(
                                Icons.check,
                                size: 20,
                                color: swatch(item).computeLuminance() > 0.45
                                    ? Colors.black
                                    : Colors.white,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
              gap,
              for (final channel in [
                ('R', r, Colors.red, (int v) => Color.fromARGB(255, v, g, b)),
                ('G', g, Colors.green, (int v) => Color.fromARGB(255, r, v, b)),
                ('B', b, Colors.blue, (int v) => Color.fromARGB(255, r, g, v)),
              ])
                Row(
                  children: [
                    SizedBox(width: 20, child: Text(channel.$1, style: bold)),
                    Expanded(
                      child: Slider(
                        value: channel.$2.toDouble(),
                        max: 255,
                        activeColor: channel.$3,
                        onChanged: (v) =>
                            set(() => selected = channel.$4(v.round())),
                      ),
                    ),
                    SizedBox(
                      width: 34,
                      child: Text('${channel.$2}', textAlign: TextAlign.end),
                    ),
                  ],
                ),
              gap,
              FilledButton(
                onPressed: () {
                  change(hex);
                  Navigator.pop(ctx);
                },
                child: const Text('Select colour'),
              ),
            ],
          ),
        );
      },
    ),
  );
}
void notify(BuildContext c, String s) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(s)));
Future<bool> confirm(BuildContext c, String text) async =>
    await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ) ??
    false;
Future<void> form(
  BuildContext c,
  String heading,
  List<Widget> Function(BuildContext, VoidCallback) fields,
  VoidCallback save, {
  String action = 'Save',
}) async {
  String? error;
  await showModalBottomSheet<void>(
    context: c,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.viewInsetsOf(ctx).bottom + 20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(heading, style: title),
            gap,
            ...fields(ctx, () => set(() {})),
            if (error != null)
              Text(error!, style: TextStyle(color: ctx.colors.error)),
            gap,
            FilledButton(
              onPressed: () {
                try {
                  save();
                  Navigator.pop(ctx);
                } on FormatException catch (e) {
                  set(() => error = e.message);
                }
              },
              child: Text(action),
            ),
          ],
        ),
      ),
    ),
  );
}

void require(bool valid, String error) {
  if (!valid) throw FormatException(error);
}

List<String> options(Book b, String key) => (b.business[key] as String)
    .split(',')
    .map((s) => s.trim())
    .where((s) => s.isNotEmpty)
    .toSet()
    .toList();
Widget empty(String text) => Padding(
  padding: const EdgeInsets.all(26),
  child: Center(child: Text(text, textAlign: TextAlign.center)),
);
