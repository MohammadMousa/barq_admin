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
import 'pages/login.dart';
import 'pages/overview.dart';
import 'pages/payments.dart';
import 'pages/settings.dart';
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

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Barq Admin',
      navigatorKey: _navigator,
      debugShowCheckedModeBanner: false,
      locale: _locale,
      localizationsDelegates: S.localizationsDelegates,
      supportedLocales: S.supportedLocales,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), isDense: true),
      ),
      home: widget.api.token == null
          ? LoginPage(api: widget.api, onSignedIn: _signedIn, onToggleLanguage: _toggleLanguage)
          : Shell(api: widget.api, onSignOut: _signOut, onToggleLanguage: _toggleLanguage),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.api, required this.onSignOut, required this.onToggleLanguage});

  final Api api;
  final VoidCallback onSignOut;
  final VoidCallback onToggleLanguage;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final pages = <(String, IconData, Widget Function())>[
      (tr(context, 'Overview', 'نظرة عامة'), Icons.dashboard, () => OverviewPage(api: api)),
      (tr(context, 'Drivers', 'السائقون'), Icons.badge, () => DriversPage(api: api)),
      (tr(context, 'Customers', 'العملاء'), Icons.people, () => CustomersPage(api: api)),
      (tr(context, 'Trips', 'الرحلات'), Icons.route, () => TripsPage(api: api)),
      (tr(context, 'Finance', 'المالية'), Icons.account_balance, () => FinancePage(api: api)),
      (tr(context, 'Payments', 'المدفوعات'), Icons.credit_card, () => PaymentsPage(api: api)),
      (tr(context, 'Settings', 'الإعدادات'), Icons.settings, () => SettingsPage(api: api)),
      (tr(context, 'Audit log', 'سجل التدقيق'), Icons.fact_check, () => AuditPage(api: api)),
    ];
    final wide = MediaQuery.sizeOf(context).width >= 900;
    void select(int i) => setState(() => _page = i);

    return Scaffold(
      appBar: AppBar(
        title: Text('${tr(context, 'Barq', 'برق')} · ${pages[_page].$1}'),
        actions: [
          TextButton(onPressed: widget.onToggleLanguage, child: Text(S.of(context).language)),
          IconButton(tooltip: S.of(context).signOut, onPressed: widget.onSignOut, icon: const Icon(Icons.logout)),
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
                      leading: Icon(pages[i].$2),
                      title: Text(pages[i].$1),
                      onTap: () {
                        Navigator.pop(context);
                        select(i);
                      },
                    ),
                ],
              ),
            ),
      body: Row(
        children: [
          if (wide) ...[
            NavigationRail(
              selectedIndex: _page,
              onDestinationSelected: select,
              labelType: NavigationRailLabelType.all,
              scrollable: true,
              destinations: [for (final p in pages) NavigationRailDestination(icon: Icon(p.$2), label: Text(p.$1))],
            ),
            const VerticalDivider(width: 1),
          ],
          // The key rebuilds the page, so changing pages always loads fresh data.
          Expanded(
            child: KeyedSubtree(key: ValueKey(_page), child: pages[_page].$3()),
          ),
        ],
      ),
    );
  }
}
