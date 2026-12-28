part of '../../app.dart';

class AuthGuard extends AutoRouteGuard {
  final Book book;
  AuthGuard(this.book);
  @override
  void onNavigation(NavigationResolver resolver, StackRouter router) =>
      resolver.next(book.authorized);
}

const tabNames = ['Bills', 'Items', 'Calendar', 'Notes'];

class AppRouter extends RootStackRouter {
  final Book book;
  AppRouter(this.book);
  @override
  List<AutoRoute> get routes => [
    NamedRouteDef(
      name: 'Home',
      path: '/',
      guards: [AuthGuard(book)],
      builder: (_, _) => const Shell(),
      children: [
        for (int i = 0; i < 4; i++)
          NamedRouteDef(
            name: tabNames[i],
            initial: i == 0,
            builder: (_, _) => const AutoRouter(),
            children: [
              NamedRouteDef(
                name: '${tabNames[i]}Root',
                path: '',
                builder: (_, _) => [
                  const Dashboard(),
                  const Catalog(),
                  const Calendar(),
                  const Notes(),
                ][i],
              ),
            ],
          ),
      ],
    ),
  ];
}

void push(BuildContext c, Widget child) => Navigator.of(
  c,
  rootNavigator: child is Editor || child is Receipt,
).push(MaterialPageRoute(builder: (_) => child));
void newBill(BuildContext c) => push(c, const Editor());
void receipt(BuildContext c, Data b) => push(c, Receipt(id: b['id']));

class Shell extends StatelessWidget {
  const Shell({super.key});
  @override
  Widget build(BuildContext context) => AutoTabsRouter(
    homeIndex: 0,
    routes: [for (final name in tabNames) PageRouteInfo(name)],
    builder: (c, child) {
      final tabs = AutoTabsRouter.of(c);
      final status = c.select<Book, String?>(
        (b) => b.conflicts.isNotEmpty
            ? 'Resolve sync conflicts'
            : b.offline
            ? 'Offline or sync failed'
            : b.pending.isNotEmpty
            ? 'Syncing ${b.pending.length} changes'
            : null,
      );
      return Scaffold(
        drawer: const Menu(),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              if (status != null)
                InkWell(
                  onTap: () => push(c, const SettingsPage()),
                  child: Text(
                    status,
                    style: TextStyle(color: c.colors.primary),
                  ),
                ),
              Expanded(child: child),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Panel(
              radius: 40,
              padding: 4,
              child: Row(
                children: [
                  for (int i = 0; i < 4; i++) ...[
                    if (i == 2)
                      IconButton.filled(
                        tooltip: 'New bill',
                        onPressed: () => newBill(
                          tabs
                                  .stackRouterOfIndex(tabs.activeIndex)
                                  ?.navigatorKey
                                  .currentContext ??
                              c,
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: AppTheme.light.primary,
                          fixedSize: const Size.square(44),
                        ),
                        icon: art(c, 11, original: true),
                      ),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(32),
                        onTap: () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          if (i == tabs.activeIndex) {
                            tabs.stackRouterOfIndex(i)?.popUntilRoot();
                          }
                          tabs.setActiveIndex(i);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              art(
                                c,
                                (tabs.activeIndex == i
                                    ? [9, 24, 29, 31]
                                    : [23, 10, 12, 13])[i],
                                selected: tabs.activeIndex == i,
                              ),
                              Text(
                                tabNames[i],
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: tabs.activeIndex == i
                                      ? c.colors.primary
                                      : c.colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
