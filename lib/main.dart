import 'dart:async';
import 'dart:convert';

import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'common.dart';
import 'pages/audit.dart';
import 'pages/customers.dart';
import 'pages/drivers.dart';
import 'pages/finance.dart';
import 'pages/insights.dart';
import 'pages/login.dart';
import 'pages/overview.dart';
import 'pages/payments.dart';
import 'pages/policy_pages.dart';
import 'pages/settings.dart';
import 'pages/sos.dart';
import 'pages/trips.dart';

// config.json is read at start, so one build can be deployed against any server.
Future<String> _apiBaseUrl() async {
  try {
    final response = await http.get(Uri.parse('config.json?t=${DateTime.now().millisecondsSinceEpoch}'));
    if (response.statusCode == 200) return jsonDecode(response.body)['apiBaseUrl'] as String;
  } on Exception {
    // Fall back to the development server.
  }
  return 'http://localhost:8083';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  runApp(AdminApp(api: Api(await _apiBaseUrl()), preferences: preferences));
}

class AdminApp extends StatefulWidget {
  const AdminApp({super.key, required this.api, required this.preferences});

  final Api api;
  final SharedPreferences preferences;

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late Locale _locale = Locale(widget.preferences.getString('language') ?? 'en');
  late ThemeMode _mode = widget.preferences.getString('theme') == 'dark' ? ThemeMode.dark : ThemeMode.light;

  @override
  void initState() {
    super.initState();
    widget.api.token = widget.preferences.getString('token');
    widget.api.onSignedOut = _forget;
  }

  void _forget() {
    widget.preferences.remove('token');
    _navigator.currentState?.popUntil((route) => route.isFirst);
    setState(() => widget.api.token = null);
  }

  Future<void> _signedIn(String token) async {
    await widget.preferences.setString('token', token);
    setState(() => widget.api.token = token);
  }

  Future<void> _signOut() async {
    try {
      await widget.api.post('/api/auth/logout');
    } on ApiException {
      // Signed out here either way.
    }
    _forget();
  }

  void _toggleLanguage() {
    setState(() => _locale = Locale(_locale.languageCode == 'ar' ? 'en' : 'ar'));
    widget.preferences.setString('language', _locale.languageCode);
  }

  void _toggleTheme() {
    setState(() => _mode = _mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
    widget.preferences.setString('theme', _mode == ThemeMode.dark ? 'dark' : 'light');
  }

  @override
  Widget build(BuildContext context) {
    formatLanguage = _locale.languageCode;
    return MaterialApp(
      title: 'Barq Admin',
      navigatorKey: _navigator,
      debugShowCheckedModeBanner: false,
      locale: _locale,
      localizationsDelegates: S.localizationsDelegates,
      supportedLocales: S.supportedLocales,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      themeMode: _mode,
      home: widget.api.token == null
          ? LoginPage(
              api: widget.api,
              onSignedIn: _signedIn,
              onToggleLanguage: _toggleLanguage,
              onToggleTheme: _toggleTheme,
            )
          : Shell(api: widget.api, onSignOut: _signOut, onToggleLanguage: _toggleLanguage, onToggleTheme: _toggleTheme),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({
    super.key,
    required this.api,
    required this.onSignOut,
    required this.onToggleLanguage,
    required this.onToggleTheme,
  });

  final Api api;
  final VoidCallback onSignOut;
  final VoidCallback onToggleLanguage;
  final VoidCallback onToggleTheme;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _page = 0;

  /// Open SOS alerts, shown in red on the navigation. There is no live event for them, so they are asked for.
  int _openSos = 0;
  Timer? _sosTimer;

  @override
  void initState() {
    super.initState();
    _countSos();
    _sosTimer = Timer.periodic(const Duration(seconds: 15), (_) => _countSos());
  }

  @override
  void dispose() {
    _sosTimer?.cancel();
    super.dispose();
  }

  Future<void> _countSos() async {
    try {
      final open = (await widget.api.get('/api/admin/sos?onlyOpen=true') as List).length;
      if (mounted && open != _openSos) setState(() => _openSos = open);
    } on ApiException {
      // The last known count stays; the next round asks again.
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final pages = <(String, IconData, Widget Function())>[
      (tr(context, 'Overview', 'نظرة عامة'), Icons.dashboard, () => OverviewPage(api: api)),
      (tr(context, 'SOS', 'الاستغاثة'), Icons.sos, () => SosPage(api: api, onChanged: _countSos)),
      (tr(context, 'Insights', 'التحليلات'), Icons.insights, () => InsightsPage(api: api)),
      (tr(context, 'Drivers', 'السائقون'), Icons.badge, () => DriversPage(api: api)),
      (tr(context, 'Customers', 'العملاء'), Icons.people, () => CustomersPage(api: api)),
      (tr(context, 'Trips', 'الرحلات'), Icons.route, () => TripsPage(api: api)),
      (tr(context, 'Finance', 'المالية'), Icons.account_balance, () => FinancePage(api: api)),
      (tr(context, 'Payments', 'المدفوعات'), Icons.credit_card, () => PaymentsPage(api: api)),
      (tr(context, 'Pages', 'الصفحات'), Icons.article, () => PolicyPages(api: api)),
      (tr(context, 'Settings', 'الإعدادات'), Icons.settings, () => SettingsPage(api: api)),
      (tr(context, 'Audit log', 'سجل التدقيق'), Icons.fact_check, () => AuditPage(api: api)),
    ];
    final wide = MediaQuery.sizeOf(context).width >= 900;
    Future<void> select(int i) async {
      if (i != _page && await mayLeave() && mounted) setState(() => _page = i);
    }

    // Which entry carries the alert count.
    const sosPage = 1;
    Widget icon(int i, Color? color) {
      final plain = Icon(pages[i].$2, size: color == null ? null : 20, color: color);
      return i == sosPage && _openSos > 0 ? Badge(label: Text(count(_openSos)), child: plain) : plain;
    }

    final page = Scaffold(
      appBar: AppBar(
        // With the rail hidden in a drawer, the menu button carries the alert.
        leading: wide
            ? null
            : Builder(
                builder: (context) => IconButton(
                  tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
                  onPressed: () => Scaffold.of(context).openDrawer(),
                  icon: _openSos > 0
                      ? Badge(label: Text(count(_openSos)), child: const Icon(Icons.menu))
                      : const Icon(Icons.menu),
                ),
              ),
        // The side rail carries the name; without it the title does.
        title: Text(wide ? pages[_page].$1 : '${tr(context, 'Barq', 'برق')} · ${pages[_page].$1}'),
        actions: [
          TextButton(onPressed: widget.onToggleLanguage, child: Text(S.of(context).language)),
          IconButton(
            tooltip: tr(context, 'Dark mode', 'الوضع الداكن'),
            onPressed: widget.onToggleTheme,
            icon: Icon(Theme.of(context).brightness == Brightness.dark ? Icons.light_mode : Icons.dark_mode),
          ),
          IconButton(
            tooltip: S.of(context).signOut,
            onPressed: () async {
              if (await mayLeave()) widget.onSignOut();
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      drawer: wide
          ? null
          : Drawer(
              child: ListView(
                children: [
                  for (var i = 0; i < pages.length; i++)
                    ListTile(
                      selected: i == _page,
                      leading: icon(i, null),
                      title: Text(pages[i].$1),
                      onTap: () {
                        Navigator.pop(context);
                        select(i);
                      },
                    ),
                ],
              ),
            ),
      // The key rebuilds the page, so changing pages always loads fresh data.
      body: KeyedSubtree(key: ValueKey(_page), child: pages[_page].$3()),
    );
    if (!wide) return page;
    return Row(
      children: [
        _Rail(
          items: [for (var i = 0; i < pages.length; i++) (pages[i].$1, icon(i, context.tokens.railInk))],
          selected: _page,
          onSelected: select,
        ),
        Expanded(child: page),
      ],
    );
  }
}

/// The dashboard's side rail: the mark, then the pages. The open page has a spark edge.
class _Rail extends StatelessWidget {
  const _Rail({required this.items, required this.selected, required this.onSelected});

  final List<(String, Widget)> items;
  final int selected;
  final void Function(int) onSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final text = Theme.of(context).textTheme.bodyMedium!;
    return Material(
      color: tokens.rail,
      child: SizedBox(
        width: 200,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8, bottom: 16),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: BarqWordmark(tr(context, 'Barq', 'برق'), color: tokens.railInk),
              ),
            ),
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Semantics(
                  selected: i == selected,
                  child: InkWell(
                    onTap: () => onSelected(i),
                    borderRadius: BorderRadius.circular(tokens.radius),
                    child: Ink(
                      decoration: BoxDecoration(
                        color: i == selected ? tokens.railInk.withValues(alpha: 0.12) : null,
                        borderRadius: BorderRadius.circular(tokens.radius),
                      ),
                      child: Row(
                        children: [
                          Container(width: 3, height: 40, color: i == selected ? tokens.spark : null),
                          const SizedBox(width: 9),
                          items[i].$2,
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              items[i].$1,
                              style: text.copyWith(
                                color: tokens.railInk,
                                fontWeight: i == selected ? FontWeight.w600 : FontWeight.w400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
